-- /cine debug partycolor: why a party member's name is light blue far away and our plain blue
-- close (player report, B121, 2026-12-22). Run 1 (qa08b/q2ff1, 2026-12-22) answered: the game types a
-- party member 6 and colors it 0.667, 0.667, 1 (UnitSelectionColor(unit, true)), others 5, 0.376,
-- 0.376, 1; a party member is NOT a recent ally. It did not answer what we paint near: friendly
-- plates were off (nameplateShowFriendlyPlayers 0, none of our names drawn) and the near wait
-- needed a plate, so it never came true. This run sets the player's own setup first and checks it.
-- Steps:
--   1 setup   CineMode on, friendly names on (the Always row), the plate cvars checked; the rows as
--             you had them logged first. Fails with the reason when a name can't draw.
--   2 group   a party with another player (waits for it)
--   3 far     YOU start 50+ yd from the member, standing still: reads, a shot CineMode on, one off
--   4 mid     20-35 yd, still: the same
--   5 near    under 15 yd, still: the same
-- Each wait shows what it sees (yards, still, in view) once a second. Q3: the color of our name on
-- a member (ourNameColor) and the game's (gameNameColor) at each distance; Q4: far head name's
-- color in the shots (CineMode on = what the player sees; off = the game's own).
-- Ledger: Tools/tests/party-name-color.md. Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps

local function Rgb(a, b, c)
	local r, g, bl = Steps.Num(a), Steps.Num(b), Steps.Num(c)
	if not (r and g and bl) then return "unreadable" end
	return ("%.3f,%.3f,%.3f"):format(r, g, bl)
end

local function Yards(unit)
	local ok, sq = pcall(UnitDistanceSquared, unit)
	sq = ok and Steps.Num(sq)
	return sq and sq > 0 and math.sqrt(sq) or nil
end

local function Members()
	local list = {}
	for i = 1, 4 do
		local unit = "party" .. i
		if UnitExists(unit) then list[#list + 1] = unit end
	end
	return list
end

-- (GetNamePlateForUnit("party1") gave none with the member on screen, runs q9eb1 and qdfd7: found by
-- the plates' own units, as a plate's unit is "nameplateN".)
local function PlateOf(unit)
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local shows = Steps.UnitOf(plate)
		if shows and ns.Flag(UnitIsUnit(shows, unit)) == true then return plate end
	end
	return nil
end

-- the name color the game drew on a plate (none: no plate for the unit), and ours: the text of ours
-- whose plate shows this unit (none: not drawn). Run q9eb1 read ours through GetNamePlateForUnit and
-- got none while a name of ours was on screen (shot of run 1): ours is found by the unit it shows.
local function PlateColours(plate, unit)
	local game, ours = "none", "none"
	local frame = plate and plate.UnitFrame
	if frame and frame.name and frame.name.GetTextColor then
		local ok, a, b, c = pcall(frame.name.GetTextColor, frame.name)
		game = ok and Rgb(a, b, c) or "error"
	end
	if ns.PlateNameEach then
		ns.PlateNameEach(function(owner, text)
			local shows = Steps.UnitOf(owner) or (owner.unit) or (owner.UnitFrame and owner.UnitFrame.unit)
				or (owner.GetParent and owner:GetParent() and Steps.UnitOf(owner:GetParent()))
			if shows and text.drawn and text.GetTextColor and ns.Flag(UnitIsUnit(shows, unit)) == true then
				local ok, a, b, c = pcall(text.GetTextColor, text)
				ours = ok and Rgb(a, b, c) or "error"
			end
		end)
	end
	return game, ours
end

local function Reads(r, label, unit)
	local plate = PlateOf(unit)
	local game, ours = PlateColours(plate, unit)
	local yards = Yards(unit)
	r:Fields(label .. " " .. unit, {
		party = function() return UnitInParty(unit) end,
		selTypeExt = function() return _G.UnitSelectionType(unit, true) end,
		selType = function() return _G.UnitSelectionType(unit, false) end,
		selColorExt = function() return Rgb(UnitSelectionColor(unit, true)) end,
		selColor = function() return Rgb(UnitSelectionColor(unit, false)) end,
		recentAlly = function() return ns.IsRecentAlly and ns.IsRecentAlly(unit) end,
		pvp = function() return UnitIsPVP(unit) end,
		plateKind = function() return ns.PlateKind and ns.PlateKind(unit) end,
		nameRow = function() return ns.NameRowOf and ns.NameRowOf(nil, unit) end,
		hasPlate = function() return plate ~= nil end,
		gameNameColor = function() return game end,
		ourNameColor = function() return ours end,
		yards = function() return yards and math.floor(yards + 0.5) or "unknown" end,
		visible = function() return UnitIsVisible(unit) end,
		speed = function() return GetUnitSpeed("player") end,
	})
end

-- A need that says what it sees: the member's distance, whether you stand still, whether they
-- are on screen. opts.min / opts.max in yards.
Steps.DefineNeed("partyAt", {
	ask = "Stand where the party member is the asked distance away.",
	read = function(opts, info)
		info.min, info.max = opts.min or 0, opts.max or 999
		info.moving = (GetUnitSpeed("player") or 0) > 0
		info.yards, info.unit, info.onScreen = nil, nil, false
		for _, unit in ipairs(Members()) do
			local yards = Yards(unit)
			if yards and UnitIsVisible(unit) then
				info.yards, info.unit = yards, unit
				-- (on screen: the camera faces them, by the plate's or the head's screen spot)
				local plate = PlateOf(unit)
				info.onScreen = plate and plate.IsVisible and plate:IsVisible() or false
				if yards >= info.min and yards <= info.max and not info.moving then return true end
			end
		end
		return false
	end,
	line = function(info)
		return ("member %s at %s yd (need %d to %d), you %s"):format(info.unit or "?", info.yards and
			math.floor(info.yards + 0.5) or "unknown", info.min or 0, info.max or 0,
			info.moving and "MOVING: stand still" or "still")
	end,
})

local SPOTS = {
	{ key = "far", title = "FAR, 50+ yd", min = 50, max = 120,
		ask = "FAR: walk until your party member is 50+ yards away, turn so they are on screen, and stand still. It goes on by itself." },
	{ key = "mid", title = "MID, 20-35 yd", min = 20, max = 35,
		ask = "MID: walk back until they are 20 to 35 yards away, on screen, and stand still. It goes on by itself." },
	{ key = "near", title = "NEAR, under 15 yd", min = 0, max = 15,
		ask = "NEAR: walk up to them, under 15 yards, on screen, and stand still. It goes on by itself." },
}

local function SpotStep(spot)
	return { key = spot.key, title = spot.title, run = function(r)
		if not Steps.Need(r, "partyAt", { min = spot.min, max = spot.max, ask = spot.ask }) then
			return r:Skip("you couldn't be " .. spot.title)
		end
		local _, _, info = Steps.Read("partyAt", { min = spot.min, max = spot.max })
		local unit = info and info.unit or Members()[1]
		if not unit then return r:Skip("no party unit") end
		for _, cine in ipairs({ true, false }) do
			if not Steps.Cine(r, cine) then return end
			r:Sleep(1)
			local label = spot.key .. (cine and " CineMode on" or " CineMode off")
			Reads(r, label, unit)
			if cine then
				local _, ours = PlateColours(PlateOf(unit), unit)
				local want = Rgb(UnitSelectionColor(unit, true))
				r:Verdict(ours == want, ("%s: our name's color %s is the game's %s for them"):format(spot.key, ours, want))
			end
			r:Shot(label .. ": " .. unit .. "'s name over their head or plate (brightest letter pixels)")
		end
		Steps.Cine(r, true)
		r:Log(spot.title .. " read and shot, CineMode on and off")
	end }
end

local function Setup(r)
	local rows = {}
	for _, key in ipairs(Steps.FRIEND_ROWS) do rows[#rows + 1] = key .. "=" .. tostring(ns.db[key]) end
	r:Log("your friendly rows before: " .. table.concat(rows, " "))
	if not Steps.Cine(r, true) then return end
	r:Sleep(2.5) -- (your own rows kept: run q9eb1 turned Always names for all off and no name of ours drew)
	local cvars = {}
	for _, name in ipairs({ "nameplateShowFriendlyPlayers", "nameplateShowFriends", "UnitNameFriendlyPlayerName",
		"nameplateMaxDistance", "nameplateShowOnlyNameForFriendlyPlayerUnits" }) do
		cvars[#cvars + 1] = name .. "=" .. tostring(GetCVar(name))
	end
	r:Log("cvars now: " .. table.concat(cvars, " "))
	r:Log(("recent allies on %s; our plate names drawn now: %s"):format(tostring(ns.RECENT_ALLIES_ON), (function()
		local n = 0
		if ns.PlateNameEach then ns.PlateNameEach(function(_, text) if text.drawn then n = n + 1 end end) end
		return n
	end)()))
	r:Verdict(ns.IsCineModeOn and ns.IsCineModeOn() and true or false, "CineMode on")
	r:Verdict(GetCVar("nameplateShowFriendlyPlayers") == "1",
		"the game's friendly player plates are on (names of ours can only draw on a plate)")
end

local function Group(r)
	if not Steps.Need(r, "group") then return r:Skip("no party with another player") end
	r:Log(("group: %d member(s) incl. you"):format(GetNumGroupMembers()))
	r:Verdict(#Members() > 0, #Members() .. " party unit(s) to read")
end

ns.TestKit.Define({
	name = "partycolor",
	key = "partyColorTest",
	title = "Party name color",
	about = "a party member's name over their head and plate, far, mid and near, CineMode on and off",
	needs = "WoW Forever, grouped with another player, start 50+ yd from them standing still",
	cineMode = true,
	gamepad = false,
	settings = Steps.FRIEND_ROWS,
	cvars = { "nameplateShowFriendlyPlayers", "nameplateShowFriends", "UnitNameFriendlyPlayerName" },
	files = { "Plates/NameRowLook.lua", "Plates/PlateParts.lua" },
	steps = {
		{ key = "setup", title = "CineMode on, friendly names on", handsOff = true, run = Setup },
		{ key = "group", title = "a party with another player", handsOff = true, run = Group },
		SpotStep(SPOTS[1]),
		SpotStep(SPOTS[2]),
		SpotStep(SPOTS[3]),
	},
})

-- /cine debug enemyyellow: an enemy player who is PvP flagged while you aren't, on the Cinematic name theme: our name
-- soft yellow, soft red once both can attack (ns.NameFoeColor, 2026-12-27; ledger Tools/tests/enemy-flag-names.md).
-- Hands off: it takes the first such player whose nameplate comes up.
local SOFT = { yellow = "1.000,0.851,0.467", red = "1.000,0.420,0.369" }
local function EnemyPlate()
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local unit = Steps.UnitOf(plate)
		if unit and ns.Flag(UnitIsPlayer(unit)) and ns.Flag(UnitCanAttack("player", unit)) then return plate, unit end
	end
	return nil
end
Steps.DefineNeed("flaggedEnemyUnflaggedYou", {
	ask = "Hands off once you're PvP unflagged: have a PvP flagged player of the other faction in view. It goes on by itself.",
	read = function(_, info)
		info.you = ns.Flag(UnitIsPVP("player")) and true or false
		info.enemy = EnemyPlate() ~= nil
		return info.enemy and not info.you
	end,
	line = function(info)
		return ("you are %s; %s"):format(info.you and "PvP FLAGGED (needs you unflagged)" or "not flagged",
			info.enemy and "a flagged enemy is in view" or "no flagged enemy in view")
	end,
})
local function YellowStep(r)
	for key, value in pairs({ plateNameStyle = true, handleNames = true, handlePlates = true, nameAlwaysEnemies = true,
		followEnemyNames = false, followEnemyPlates = false, nameTheme = "cinematic" }) do r:Set(key, value) end
	for _, row in ipairs({ "all", "Enemies" }) do
		for _, setting in ipairs({ "Colour", "Enemies", "Hostile", "Neutral" }) do r:Set(ns.NameLookKey(row, setting), nil) end
	end
	r:Set("plateNameColour", true)
	ns.NameRowsChanged()
	ns.RefreshPlateNameStyle()
	if not Steps.Cine(r, true) then return end
	if not Steps.Need(r, "flaggedEnemyUnflaggedYou") then return r:Skip("no flagged enemy while you're unflagged") end
	r:Sleep(1.5)
	local plate, unit = EnemyPlate()
	if not plate then return r:Skip("they were gone at once") end
	local game, ours = PlateColours(plate, unit)
	r:Fields("enemy " .. unit, {
		youCan = function() return UnitCanAttack("player", unit) end,
		theyCan = function() return UnitCanAttack(unit, "player") end,
		pvp = function() return UnitIsPVP(unit) end,
		youPvp = function() return UnitIsPVP("player") end,
		selColor = function() return Rgb(UnitSelectionColor(unit, false)) end,
		picked = function() return ns.NameFoeColor(unit, ns.NameRowOf(plate.UnitFrame, unit)) end,
		gameNameColor = function() return game end,
		ourNameColor = function() return ours end,
	})
	r:Verdict(ours == SOFT.yellow, ("our name is %s, wanted soft yellow %s (soft red %s)"):format(ours, SOFT.yellow, SOFT.red))
	r:Shot("a flagged enemy while you aren't flagged: soft yellow")
end
-- Enemy players on Never: the game's own name on an unflagged one (no nameplate) goes, by its setting.
local NAME_CVAR = "UnitNameEnemyPlayerName"
Steps.DefineNeed("unflaggedEnemyTarget", {
	ask = "Target a player of the other faction who is NOT PvP flagged, close by, and stand still with them in view for 10 s.",
	read = function(_, info)
		local theirs, yours = UnitFactionGroup("target"), UnitFactionGroup("player")
		info.player = ns.Flag(UnitExists("target")) and ns.Flag(UnitIsPlayer("target")) and theirs ~= nil and theirs ~= yours
		info.flagged = info.player and ns.Flag(UnitIsPVP("target"))
		return info.player and not info.flagged and not ns.playerMoving and ns.Flag(CheckInteractDistance("target", 4)) or false
	end,
	line = function(info)
		return not info.player and "no player of the other faction targeted" or info.flagged and "your target is PvP flagged, pick another"
			or "found: closer (28 yd) or stand still"
	end,
})
local function NeverStep(r)
	if not Steps.Cine(r, true) then return end
	r:Set("handleNames", true)
	r:Set("followEnemyNames", false)
	if not Steps.Need(r, "unflaggedEnemyTarget") then return r:Skip("no unflagged enemy to target") end
	r:Set("nameAlwaysEnemies", true)
	ns.NameRowsChanged()
	r:Sleep(1.5)
	r:Verdict(GetCVar(NAME_CVAR) == "1", "Enemy players on Always: the game's setting is " .. tostring(GetCVar(NAME_CVAR)) .. ", wanted 1")
	r:Shot("Enemy players on Always: your target's name is up")
	local on = {}
	for key, value in pairs(ns.db) do
		if value == true and type(key) == "string" and key:find("^name%a+Enemies$") then on[#on + 1] = key end
	end
	for _, key in ipairs(on) do r:Set(key, false) end
	ns.NameRowsChanged()
	r:Sleep(1.5)
	r:Verdict(GetCVar(NAME_CVAR) == "0", "Enemy players on Never: the game's setting is " .. tostring(GetCVar(NAME_CVAR)) .. ", wanted 0")
	r:Shot("Enemy players on Never: no name on your target")
end
ns.TestKit.Define({
	name = "enemyyellow",
	key = "enemyYellowTest",
	title = "Flagged enemy's name in soft yellow",
	about = "the Cinematic name theme: a flagged enemy player while you aren't flagged is soft yellow",
	needs = "WoW Forever, you NOT PvP flagged, near players of the other faction: target an unflagged one, then hands off till a flagged one is in view",
	cineMode = true,
	gamepad = false,
	putBack = function()
		ns.NameRowsChanged()
		ns.RefreshPlateNameStyle()
	end,
	files = { "Plates/PlateParts.lua" },
	steps = {
		{ key = "never", title = "Enemy players on Never: an unflagged one's name goes", run = NeverStep },
		{ key = "yellow", title = "a flagged enemy, you unflagged", run = YellowStep },
	},
})
