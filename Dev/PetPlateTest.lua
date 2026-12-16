-- /cine debug petplate: why your pet's nameplate isn't there out of
-- CineMode (user, Forever 2026-11-19: after the Preview Match test, its
-- plate stayed away with CineMode off). Per read: the pet's plate there or
-- not, shown, its alpha, the game's unit frame on it shown or hidden, asleep
-- in Cinematic's plate sleep (PlateSleep.lua hides the game's frame of a
-- sleeping plate), our alpha on it, the fade's own account
-- (ns.DescribePlateNameKept), and every nameplate setting that decides a
-- friendly pet's plate.
--
-- A kit test (Dev/TestKit.lua). Steps:
--   1 pet    your pet out (it waits for you to call it, no time limit)
--   2 asis   its plate read as things are now
--   3 on     CineMode turned on, 3 s to settle, read (PASS/FAIL: plate there)
--   4 off    CineMode turned off, 3 s to settle, read (PASS/FAIL: plate
--            there, awake, the game's unit frame on it shown)
-- CineMode put back as it was at the end. Into CinematicDB.petPlateLog.
-- Dev copy only.
local _, ns = ...

local SETTLE = 3
local CVARS = { "nameplateShowAll", "nameplateShowFriends", "nameplateShowFriendlyPets",
	"nameplateShowFriendlyPlayerPets", "nameplateShowFriendlyMinions", "nameplateShowFriendlyPlayerMinions",
	"nameplateShowFriendlyGuardians", "nameplateShowFriendlyPlayerGuardians", "nameplateShowFriendlyNPCs",
	"nameplateShowFriendlyPlayers", "nameplateShowOnlyNames", "nameplateShowOnlyNameForFriendlyPlayerUnits",
	"UnitNameFriendlyPetName" }

local function Say(value)
	if value == nil then return "nil" end
	if issecretvalue and issecretvalue(value) then return "secret" end
	if type(value) == "number" then return ("%.2f"):format(value) end
	return tostring(value)
end
local function Call(object, method, ...)
	if not (object and object[method]) then return nil end
	local ok, value = pcall(object[method], object, ...)
	return ok and value or nil
end
local function CVar(name)
	local get = C_CVar and C_CVar.GetCVar or GetCVar
	local ok, value = pcall(get, name)
	return ok and value or "?"
end
local function CineOn() return ns.IsCineModeOn and ns.IsCineModeOn() and true or false end
local function SetCine(on)
	if not (ns.IsCineModeOn and Cinematic_ToggleCineMode) then return end
	if CineOn() ~= on then Cinematic_ToggleCineMode() end
end

-- One read of the pet's plate, in one log line.
local function Read(r, label)
	local facts = { label = label, cine = CineOn(), pet = UnitExists("pet") and true or false }
	local plate = C_NamePlate and C_NamePlate.GetNamePlateForUnit and C_NamePlate.GetNamePlateForUnit("pet")
	facts.plate = plate ~= nil
	local parts = { ("%s: CineMode %s, pet %s, plate %s"):format(label, tostring(facts.cine), tostring(facts.pet),
		plate and tostring(plate:GetName() or "unnamed") or "NONE") }
	if plate then
		facts.forbidden = Call(plate, "IsForbidden") and true or false
		facts.shown = Call(plate, "IsShown")
		facts.asleep = ns.PlateAsleep and ns.PlateAsleep(plate) or false
		local frame = plate.UnitFrame
		facts.frameShown = frame and Call(frame, "IsShown")
		facts.frameVisible = frame and Call(frame, "IsVisible")
		parts[#parts + 1] = ("forbidden %s, plate shown %s alpha %s, unit frame shown %s visible %s alpha %s, asleep %s, our alpha %s"):format(
			tostring(facts.forbidden), Say(facts.shown), Say(Call(plate, "GetAlpha")), Say(facts.frameShown),
			Say(facts.frameVisible), Say(frame and Call(frame, "GetAlpha")), tostring(facts.asleep),
			Say(frame and frame.cinematicAlpha))
		if ns.DescribePlateNameKept then
			local ok, text = pcall(ns.DescribePlateNameKept, "pet", plate)
			parts[#parts + 1] = "fade: " .. (ok and tostring(text) or ("error " .. tostring(text)))
		end
	end
	local cvars = {}
	for _, name in ipairs(CVARS) do cvars[#cvars + 1] = name:gsub("^nameplate", "") .. "=" .. tostring(CVar(name)) end
	parts[#parts + 1] = "cvars " .. table.concat(cvars, " ")
	if ns.plateSleep and ns.plateSleep.Describe then parts[#parts + 1] = ns.plateSleep.Describe() end
	r:Log(table.concat(parts, " | "))
	return facts
end

ns.TestKit.Define({
	name = "petplate",
	key = "petPlate",
	title = "Pet plate check",
	about = "your pet's nameplate read with CineMode on and off: there, asleep or hidden, and why",
	needs = "A pet (hunter, warlock...); out of a fight",
	cineMode = true, -- (steps 3 and 4 turn it on and off themselves)
	cvars = CVARS,
	files = { "Plates/PlateSleep.lua", "Effects.lua" },
	setup = function(r) r:Keep("cineWas", CineOn()) end,
	putBack = function(extra)
		local was = extra.cineWas
		if was == nil or was == "<nil>" then return "nothing of its own" end
		SetCine(was)
		return "CineMode back " .. (was and "on" or "off")
	end,
	steps = {
		{ key = "pet", title = "your pet out", run = function(r)
			if UnitExists("pet") then return r:Log("pet already out") end
			r:WaitFor("Call your pet.", { events = { "UNIT_PET" },
				filter = function(_, unit) return unit == "player" and UnitExists("pet") end })
			r:Sleep(1)
		end },
		{ key = "asis", title = "its plate as things are", handsOff = true, run = function(r)
			Read(r, "as it was")
		end },
		{ key = "on", title = "CineMode on", seconds = SETTLE, run = function(r)
			SetCine(true)
			r:Sleep(SETTLE)
			local on = Read(r, "CineMode on")
			r:Verdict(on.plate, "pet's plate there with CineMode on")
		end },
		{ key = "off", title = "CineMode off", seconds = SETTLE, run = function(r)
			SetCine(false)
			r:Sleep(SETTLE)
			local off = Read(r, "CineMode off")
			r:Verdict(off.plate, "pet's plate there with CineMode off")
			if off.plate then
				r:Verdict(not off.asleep, "pet's plate awake with CineMode off (asleep = the game's frame hidden by us)")
				r:Verdict(off.frameShown == true, "the game's unit frame on it shown with CineMode off")
			end
		end },
	},
})

-- /cine debug minionplates: does the game's own Minions setting (and Minor)
-- decide an NPC-owned summon's plate (a mob's totem, pet or guardian)?
-- (Asked 2026-12-15 for the Respect Blizzard lines on the Enemy tab, which
-- name a Minions or Minor setting that is off. Our rows call a unit a minion
-- only if a player controls it; the game's own rule for an NPC's summon is
-- NOT KNOWN.) Four cells with enemy plates and Always Show on: Minions x
-- Minor, each on or off (the Minions setting's pets, guardians and totems
-- together). Each: the summon's plate there or not, by its GUID, with the
-- game's settings read back. Steps:
--   1 near   target an enemy NPC's summon (a totem, pet or guardian a mob
--            made, not a player's), out of a fight: its GUID and facts logged
--   2 clear  clear your target (Escape): a target keeps its plate whatever
--            the settings say, so the four cells read it untargeted
--   3 cells  the four cells, hands off, ~2 s each; the settings given back
-- Dev copy only. Probe: logs, with a verdict only that the settings held.
do
	local SETTLE_CELL = 2
	local MINIONS = { "nameplateShowEnemyMinions", "nameplateShowEnemyPets", "nameplateShowEnemyGuardians",
		"nameplateShowEnemyTotems" }
	local WATCH = { "nameplateShowAll", "nameplateShowEnemies", "nameplateShowEnemyMinions", "nameplateShowEnemyPets",
		"nameplateShowEnemyGuardians", "nameplateShowEnemyTotems", "nameplateShowEnemyMinus", "nameplateMaxDistance" }
	local guid -- (the summon's, from step 1)
	local held = {}
	local function Cell(minions, minor)
		local values = { nameplateShowAll = "1", nameplateShowEnemies = "1", nameplateShowEnemyMinus = minor and "1" or "0" }
		for _, name in ipairs(MINIONS) do values[name] = minions and "1" or "0" end
		return ns.CVarSet("Minion plates test", "/cine debug minionplates", { secure = true, values = values })
	end
	local function Let(set)
		if set then ns.ApplyCVarSet(set, false) end
	end
	local function Ask(fn, ...)
		local ok, a, b = pcall(fn, ...)
		if not ok or (issecretvalue and (issecretvalue(a) or issecretvalue(b))) then return "?" end
		return a, b
	end
	-- The plate of the unit with this GUID, if the game has one up.
	local function PlateOf(wanted)
		for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
			local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
			if unit and Ask(UnitGUID, unit) == wanted then return plate, unit end
		end
	end
	local function Settings()
		local list = {}
		for _, name in ipairs(WATCH) do
			local ok, value = pcall(C_CVar and C_CVar.GetCVar or GetCVar, name)
			list[#list + 1] = name:gsub("^nameplateShow", "") .. "=" .. tostring(ok and value or "?")
		end
		return table.concat(list, " ")
	end
	-- (A totem: the one kind of summon the API names. Run q512b took a wild
	-- Stonetusk Boar for one: any attackable NPC passed.)
	local function IsSummon(unit)
		return UnitExists(unit) and Ask(UnitCanAttack, "player", unit) == true
			and Ask(UnitIsPlayer, unit) == false and Ask(UnitPlayerControlled, unit) == false
			and Ask(UnitCreatureType, unit) == "Totem"
	end
	ns.TestKit.Define({
		name = "minionplates",
		key = "minionPlates",
		title = "Minions setting and an NPC's summon",
		about = "whether the game's Minions setting decides the plate of a summon an enemy NPC made",
		needs = "An enemy NPC's summon (a mob's totem, pet or guardian) in view, out of a fight",
		cineMode = true,
		cvars = WATCH,
		files = { "Plates/FollowGame.lua", "Effects.lua" },
		putBack = function()
			for _, set in pairs(held) do Let(set) end
			held = {}
			return "the four cells' settings let go"
		end,
		steps = {
			{ key = "near", title = "target an NPC's summon", run = function(r)
				local function Facts(unit)
					local type1 = Ask(UnitCreatureType, unit)
					r:Log(("%s: name %s, type %s, family %s, class %s, level %s, controlled %s, our kind %s"):format(
						unit, tostring(Ask(UnitName, unit)), tostring(type1),
						tostring(_G.UnitCreatureFamily and Ask(_G.UnitCreatureFamily, unit)),
						tostring(Ask(UnitClassification, unit)), tostring(Ask(UnitLevel, unit)),
						tostring(Ask(UnitPlayerControlled, unit)), tostring(ns.PlateKind and ns.PlateKind(unit))))
					-- (The game's own plate code asks UnitIsMinion for "minion", and
					-- UnitClassification == "minus" for "minor": Blizzard_NamePlateUnitFrame.lua.)
					r:Log(("%s: UnitIsMinion %s"):format(unit, tostring(_G.UnitIsMinion and Ask(_G.UnitIsMinion, unit))))
				end
				if not IsSummon("target") then
					r:WaitFor("Target an enemy NPC's summon: a totem, pet or guardian a mob made, not a player's. Out of a fight.",
						{ check = function() return IsSummon("target") end })
				end
				guid = Ask(UnitGUID, "target")
				r:Verdict(type(guid) == "string", "the summon's GUID read")
				Facts("target")
				-- (Run q9f0a: untargeted with everything on, its plate was NONE. Is
				-- it there while targeted, and how far is it? Not known which.)
				local plate0, unit0 = PlateOf(guid)
				r:Log(("targeted: plate %s%s, visible %s, within 40 yd by UnitInRange %s, plates up %d"):format(
					plate0 and "THERE" or "NONE", unit0 and (" as " .. unit0) or "", tostring(Ask(UnitIsVisible, "target")),
					tostring(Ask(UnitInRange, "target")), #(C_NamePlate.GetNamePlates() or {})))
				r:Log("settings now: " .. Settings())
			end },
			{ key = "clear", title = "clear your target", run = function(r)
				if UnitExists("target") then
					r:WaitFor("Clear your target (Escape), the summon in view.", { check = function() return not UnitExists("target") end })
				end
				r:Sleep(1)
				local plate = PlateOf(guid)
				local names = {}
				for _, each in ipairs(C_NamePlate.GetNamePlates() or {}) do
					local token = each.namePlateUnitToken or (each.UnitFrame and each.UnitFrame.unit)
					names[#names + 1] = token and tostring(Ask(UnitName, token)) or "?"
				end
				r:Log("untargeted, settings as they were: plate " .. (plate and "THERE" or "NONE") .. " | plates up: "
					.. (#names > 0 and table.concat(names, ", ") or "none") .. " | " .. Settings())
			end },
			{ key = "cells", title = "Minions x Minor cells", handsOff = true, run = function(r)
				if type(guid) ~= "string" then return r:Skip("no summon picked in step near") end
				for _, cell in ipairs({ { true, true }, { false, true }, { true, false }, { false, false } }) do
					-- (One set held at a time: the last let go before the next.)
					for _, old in pairs(held) do Let(old) end
					held = {}
					local set = Cell(cell[1], cell[2])
					held[#held + 1] = set
					ns.ApplyCVarSet(set, true)
					r:Sleep(SETTLE_CELL)
					local plate, unit = PlateOf(guid)
					local now = Settings()
					local label = ("Minions %s, Minor %s"):format(cell[1] and "on" or "off", cell[2] and "on" or "off")
					r:Verdict(now:find("EnemyMinions=" .. (cell[1] and "1" or "0"), 1, true) ~= nil
						and now:find("EnemyMinus=" .. (cell[2] and "1" or "0"), 1, true) ~= nil,
						label .. ": the settings held (" .. now .. ")")
					r:Log(("%s: summon's plate %s%s, in a fight %s"):format(label, plate and "THERE" or "NONE",
						unit and (" as " .. unit) or "", tostring(InCombatLockdown())))
					-- (The control: with everything on its plate must be up, else the
					-- other cells say nothing: out of range or view.)
					if cell[1] and cell[2] then
						r:Verdict(plate ~= nil, "control: all on, the summon's plate is up (else it is out of range or view)")
						if not plate then return end
					end
				end
				for _, set in pairs(held) do Let(set) end
				held = {}
			end },
		},
	})
end

-- /cine debug petname: pet names over heads in CineMode (user, Forever
-- 2026-12-07, screenshots of two hunters' pets in a city: "GreenTony",
-- "Jexen Lightspire" looked bad). Run q0509 settled who and why: our text on
-- the pet's plate, its letters sharp (plate not simplified, scale as the UI's,
-- no SetTextHeight fallback, drawing it straight or at the UI's scale changed
-- nothing), but in the game's UnitSelectionColor for a player's pet, pure blue
-- (0, 0, 253 in the shot), no outline, no shadow, over a dark street. Fixed:
-- a friendly player's pet takes the row's Friends colour, as its owner
-- (PlateParts.lua TintUnit). This test now checks that colour.
-- Steps:
--   1 near  you target a pet (another player's or your own): in CineMode its
--           name shows as your target (untargeted, none: run q1a0f)
--   2 on    CineMode on, 3 s, every pet plate and up to 3 players' read (plate
--           and frame scale, simplified, the game's name, our text's font,
--           size, scale, shadow, outline, colour before your target's tint,
--           its height in screen pixels). PASS/FAIL per pet name of ours
--           shown (hidden ones keep their last colour, run q4351): its
--           colour is the row's Friends colour (blue 0.4, 0.4, 1 to start),
--           never the pure blue. Shot plain and with a background behind the
--           pets' names
--   3 off   CineMode off, 3 s, the same reads (the game's own look), shot
--   4 hidden  the UI hidden as by our Hide the UI key (user, 2026-12-14: pet
--           names stay up). By a pet, NOT targeted (a target's name has a
--           setting of its own). Hands off, a read and a shot per way: UI up,
--           hidden, in-world UI off too (SetInWorldUIVisibility), pet plates
--           off, then CineMode off with the pet name settings as yours, on
--           and off. Which shots have the name says who draws it (a plate or
--           the game over the head) and what hides it
-- CineMode put back as it was. Into CinematicDB.petNameLog. Dev copy only.
do
	local NAME_CVARS = { "nameplateSimplifiedTypes", "nameplateSimplifiedScale", "nameplateGlobalScale",
		"nameplateMinScale", "nameplateMaxScale", "nameplateSelectedScale", "nameplateLargerScale",
		"nameplateMaxDistance", "nameplateShowOnlyNames", "nameplateShowFriendlyPets", "nameplateShowFriendlyPlayerPets",
		"nameplateShowFriendlyMinions", "nameplateShowFriendlyPlayerMinions", "UnitNameFriendlyPetName",
		"UnitNameFriendlyMinionName", "uiScale", "useUiScale" }
	local MAX_PETS, MAX_PLAYERS = 6, 3

	local function Font(fs)
		local ok, file, size, flags = pcall(fs.GetFont, fs)
		if not ok then return "font ?" end
		return ("%s %s [%s]"):format(tostring(file and file:match("[^\\/]+$") or file), Say(size), tostring(flags))
	end
	-- What kind of unit a plate is for: pet, player or other.
	local function Kind(unit)
		local okP, player = pcall(UnitIsPlayer, unit)
		if okP and player == true then return "player" end
		local okO, others = pcall(function() local f = _G.UnitIsOtherPlayersPet; return f and f(unit) end)
		local okM, mine = pcall(UnitIsUnit, unit, "pet")
		local okC, controlled = pcall(UnitPlayerControlled, unit)
		if (okO and others == true) or (okM and mine == true) or (okC and controlled == true) then return "pet" end
		return "other"
	end
	-- One plate in one log line; returns its facts.
	local function ReadPlate(r, label, plate, unit)
		local facts = { plate = plate, unit = unit }
		local okN, name = pcall(UnitName, unit)
		local okMin, minion = pcall(function() local f = _G.UnitIsMinion; return f and f(unit) end)
		local okD, near = pcall(CheckInteractDistance, unit, 4)
		local uf = plate.UnitFrame
		local parts = { ("%s %s %s (%s): minion %s, within 28y %s"):format(label, unit, Kind(unit),
			okN and Say(name) or "?", okMin and Say(minion) or "?", okD and Say(near) or "?") }
		local ui = UIParent:GetEffectiveScale()
		parts[#parts + 1] = ("plate scale %s eff %s alpha %s, frame eff %s, simplified %s, UI eff %s"):format(
			Say(Call(plate, "GetScale")), Say(Call(plate, "GetEffectiveScale")), Say(Call(plate, "GetAlpha")),
			Say(uf and Call(uf, "GetEffectiveScale")), Say(uf and (uf.IsSimplified and Call(uf, "IsSimplified") or uf.isSimplified)),
			Say(ui))
		local game = uf and uf.name
		if game then
			local okC, _, _, _, a = pcall(game.GetTextColor, game)
			parts[#parts + 1] = ("game name shown %s alpha %s color alpha %s, %s, eff %s"):format(
				Say(Call(game, "IsShown")), Say(Call(game, "GetAlpha")), okC and Say(a) or "?", Font(game),
				Say(Call(game, "GetEffectiveScale")))
		end
		local text = ns.PlateNameText and ns.PlateNameText(plate)
		if not text and ns.PlateNameState then text = select(5, ns.PlateNameState(plate)) end
		facts.text = text
		if text then
			local okO, object = pcall(text.GetFontObject, text)
			object = okO and object or nil
			local family = object and ns.plateFamilyBase and ns.plateFamilyBase[object] or false
			local objectSize = object and select(2, object:GetFont())
			local own = ns.plateNameOwn and ns.plateNameOwn[text]
			local set = own and own.set
			local okS, _, fontSize = pcall(text.GetFont, text)
			facts.size = okS and fontSize or nil
			local fallback = family and objectSize and set and math.abs(objectSize - set) >= 0.05 or false
			local okSh, sx, sy = pcall(text.GetShadowOffset, text)
			local eff = Call(text, "GetEffectiveScale")
			local high = Call(text, "GetStringHeight")
			local _, screenHigh = GetPhysicalScreenSize()
			local px = type(eff) == "number" and type(high) == "number" and screenHigh and high * eff * screenHigh / 768
			facts.eff, facts.px = eff, px
			parts[#parts + 1] = ("ours shown %s alpha %s, %s, object %s family %s object size %s, asked %s, "
				.. "SetTextHeight fallback %s, ours on %s"):format(
				Say(Call(text, "IsShown")), Say(Call(text, "GetAlpha")), Font(text),
				tostring(object and (Call(object, "GetName") or tostring(object)) or "none"), tostring(family),
				Say(objectSize), Say(set), tostring(fallback), tostring(ns.PlateNameOursOn and ns.PlateNameOursOn(text)))
			local okRgb, cr, cg, cb = pcall(text.GetTextColor, text)
			facts.r, facts.g, facts.b = text.baseR, text.baseG, text.baseB
			facts.shown = Call(text, "IsShown") == true
			local row = ns.NameRowOf and ns.NameRowOf(text:GetParent(), unit)
			facts.friends = row and ns.NameLookValue and ns.NameLookValue(row, "Friends")
			facts.row = row
			parts[#parts + 1] = ("row %s Friends %s, colour now %s,%s,%s, before target tint %s,%s,%s, pvp %s"):format(
				tostring(row), tostring(facts.friends), okRgb and Say(cr) or "?", okRgb and Say(cg) or "?",
				okRgb and Say(cb) or "?", Say(facts.r), Say(facts.g), Say(facts.b), Say(select(2, pcall(UnitIsPVP, unit))))
			parts[#parts + 1] = ("scale %s eff %s ignore parent %s counterIgnore %s text scale %s, shadow %s,%s rim %s, "
				.. "size %s px %s pxPer %s pxBase %s, string height %s = %s screen px"):format(
				Say(Call(text, "GetScale")), Say(eff), Say(Call(text, "IsIgnoringParentScale")), tostring(text.counterIgnore),
				Say(Call(text, "GetTextScale")), okSh and Say(sx) or "?", okSh and Say(sy) or "?", tostring(text.cineRim ~= nil),
				Say(text.size), Say(text.px), Say(text.pxPer), Say(text.pxBase), Say(high), Say(px))
		else
			parts[#parts + 1] = "ours: NONE on this plate"
		end
		r:Log(table.concat(parts, " | "))
		return facts
	end
	-- Every pet plate (MAX_PETS) and up to MAX_PLAYERS players', pets nearest first.
	local function ReadAll(r, label)
		local pets, players, others = {}, 0, 0
		local plates = C_NamePlate.GetNamePlates() or {}
		for _, plate in ipairs(plates) do
			local unit = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
			if unit then
				local kind = Kind(unit)
				if kind == "pet" and #pets < MAX_PETS then
					pets[#pets + 1] = ReadPlate(r, label, plate, unit)
				elseif kind == "player" and players < MAX_PLAYERS then
					players = players + 1
					ReadPlate(r, label, plate, unit)
				elseif kind == "other" then
					others = others + 1
				end
			end
		end
		r:Log(("%s: %d plates, %d pet(s) read, %d player(s) read, %d other"):format(label, #plates, #pets, players, others))
		local target = UnitExists("target") and not C_NamePlate.GetNamePlateForUnit("target")
		if target then r:Log("your target has NO plate: the game draws its name over its head") end
		-- (Nearest first: the one with the tallest name on screen.)
		table.sort(pets, function(a, b) return (a.px or 0) > (b.px or 0) end)
		return pets
	end
	local function PetTexts(pets)
		local list = {}
		for _, pet in ipairs(pets) do
			if pet.text then list[#list + 1] = pet.text end
		end
		return list
	end

	-- Step hidden's game settings, held by sets of ours (yours back as they let go).
	local PET_NAMES = { "UnitNameFriendlyPetName", "UnitNameFriendlyMinionName", "UnitNameFriendlyGuardianName",
		"UnitNameFriendlyTotemName", "UnitNameEnemyPetName", "UnitNameEnemyMinionName", "UnitNameEnemyGuardianName",
		"UnitNameEnemyTotemName", "UnitNameNonCombatCreatureName" }
	local PET_PLATES = { "nameplateShowFriendlyPlayerPets", "nameplateShowFriendlyPlayerMinions",
		"nameplateShowFriendlyPlayerGuardians", "nameplateShowFriendlyPlayerTotems", "nameplateShowEnemyPets",
		"nameplateShowEnemyMinions", "nameplateShowEnemyGuardians", "nameplateShowEnemyTotems" }
	local function Held(label, names, value)
		local values = {}
		for _, name in ipairs(names) do values[name] = value end
		return ns.CVarSet("Pet name test: " .. label, "/cine debug petname hidden: " .. label,
			{ secure = true, values = values })
	end
	local NAMES_ON, NAMES_OFF = Held("pet names on", PET_NAMES, "1"), Held("pet names off", PET_NAMES, "0")
	local PLATES_OFF = Held("pet plates off", PET_PLATES, "0")
	-- (Players' and NPCs' names too: the Hide UI key was asked to hide every name.)
	local ALL_NAMES = { "UnitNameFriendlyPlayerName", "UnitNameEnemyPlayerName", "UnitNameNPC",
		"UnitNameFriendlyPetName", "UnitNameFriendlyMinionName", "UnitNameFriendlyGuardianName",
		"UnitNameFriendlyTotemName", "UnitNameEnemyPetName", "UnitNameEnemyMinionName", "UnitNameEnemyGuardianName",
		"UnitNameEnemyTotemName", "UnitNameNonCombatCreatureName" }
	local ALL_NAMES_OFF = Held("all names off", ALL_NAMES, "0")
	local function InWorld(on)
		if _G.SetInWorldUIVisibility then return pcall(_G.SetInWorldUIVisibility, on) end
		return false, "not on this client"
	end
	-- Everything step hidden changed, put back (its end, a stop).
	local function HiddenBack()
		for _, set in ipairs({ NAMES_ON, NAMES_OFF, PLATES_OFF, ALL_NAMES_OFF }) do ns.ApplyCVarSet(set, false) end
		if not UIParent:IsShown() then
			ns.BringBackUI() -- (the game's in-world part with it; in a fight, as it ends)
		end
	end
	-- One way of hiding: who could be drawing a name now, then a shot.
	local function ReadHidden(r, label)
		r:Sleep(SETTLE)
		ReadAll(r, label)
		local shown, visible = 0, 0
		for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
			if Call(plate, "IsShown") == true then shown = shown + 1 end
			if Call(plate, "IsVisible") == true then visible = visible + 1 end
		end
		local values = {}
		for _, list in ipairs({ ALL_NAMES, PET_PLATES, { "UnitNameFocused", "nameplateShowAll" } }) do
			for _, name in ipairs(list) do values[#values + 1] = name .. "=" .. tostring(CVar(name)) end
		end
		r:Log(("%s: UI shown %s, WorldFrame shown %s, CineMode %s, fight %s, plates shown %d visible %d | %s"):format(label,
			Say(UIParent:IsShown()), Say(WorldFrame:IsShown()), tostring(CineOn()), tostring(InCombatLockdown()),
			shown, visible, table.concat(values, " ")))
		r:Shot(label)
	end

	ns.TestKit.Define({
		name = "petname",
		key = "petName",
		title = "Pet name look",
		about = "why pet names over heads look soft in CineMode: who draws them, their plate's scale, font and size",
		needs = "A pet near you (another player's or your own); out of a fight",
		cineMode = true, -- (steps 2-4 turn it on and off themselves)
		cvars = NAME_CVARS,
		files = { "Plates/PlateParts.lua", "Plates/PlateRowLook.lua", "UI/HideUI.lua" },
		setup = function(r) r:Keep("cineWas", CineOn()) end,
		putBack = function(extra)
			HiddenBack()
			local was = extra.cineWas
			if was == nil or was == "<nil>" then return "nothing of its own" end
			SetCine(was)
			return "CineMode back " .. (was and "on" or "off")
		end,
		steps = {
			{ key = "near", title = "by a pet", run = function(r)
				-- (Target it: in CineMode a pet's name shows when it's your target;
				-- untargeted there was no name of ours to read, run q1a0f.)
				if Kind("target") == "pet" then return r:Log("a pet already targeted") end
				r:WaitFor("Target a pet (another player's or your own), the camera as when its name looked soft.",
					{ check = function() return UnitExists("target") and Kind("target") == "pet" end })
			end },
			{ key = "on", title = "CineMode on, read", handsOff = true, seconds = SETTLE, run = function(r)
				SetCine(true)
				r:Sleep(SETTLE)
				local pets = ReadAll(r, "on")
				r:Verdict(#pets > 0, "a pet's plate there with CineMode on")
				local texts = PetTexts(pets)
				r:Verdict(#texts > 0, "our name text on a pet's plate")
				local colours = ns.PLATE_FRIEND_COLOURS or {}
				for _, pet in ipairs(pets) do
					if pet.text and type(pet.r) == "number" and type(pet.g) == "number" and type(pet.b) == "number" then
						local okH, hostile = pcall(UnitCanAttack, "player", pet.unit)
						local want = colours[pet.friends or ""]
						local pvp = pet.friends == "blue" and select(2, pcall(UnitIsPVP, pet.unit)) == true
						local who = ("%s's name (%s,%s,%s)"):format(pet.unit, Say(pet.r), Say(pet.g), Say(pet.b))
						if not pet.shown then
							-- (A hidden name keeps its last draw's colour, redrawn as it
							-- shows: run q4351 checked two hidden ones, green.)
							r:Log(who .. ": not shown, its colour not checked")
						elseif okH and hostile == true then
							r:Log(who .. ": an enemy's pet, left as it was")
						else
							r:Verdict(not (pet.r < 0.05 and pet.g < 0.05 and pet.b > 0.95), who .. " not the pure blue")
							if want and not pvp then
								r:Verdict(math.abs(pet.r - want[1]) < 0.02 and math.abs(pet.g - want[2]) < 0.02
									and math.abs(pet.b - want[3]) < 0.02,
									("%s is the row's Friends colour %s (%s,%s,%s)"):format(who, tostring(pet.friends),
									Say(want[1]), Say(want[2]), Say(want[3])))
							else
								r:Log(("%s: Friends %s%s, no fixed colour to check"):format(who, tostring(pet.friends),
									pvp and ", PvP flagged" or ""))
							end
						end
					end
				end
				r:Shot("CineMode on, as is")
				if #texts > 0 then r:Shot("CineMode on, pets' names", { behind = texts, pad = 6 }) end
			end },
			{ key = "off", title = "CineMode off, read", handsOff = true, seconds = SETTLE, run = function(r)
				SetCine(false)
				r:Sleep(SETTLE)
				ReadAll(r, "off")
				r:Shot("CineMode off")
			end },
			{ key = "hidden", title = "the UI hidden", run = function(r)
				r:WaitFor("Stand by a pet (another player's or your own) with other players near, in view, out of a fight, "
					.. "and TARGET the pet (CineMode shows its name then). "
					.. "Then hands off for about a minute: the UI goes and comes back by itself.",
					{ check = function() return UnitExists("target") and Kind("target") == "pet" end })
				if InCombatLockdown() then return r:Skip("in a fight: the UI can't be hidden") end
				r:Prompt("Hiding the UI, hands off.", nil, nil, nil, true)
				-- (Yours: saved while CineMode or a held set has them, else as they are.)
				local yours = {}
				for _, name in ipairs(ALL_NAMES) do
					local saved = ns.db and ns.db.savedCVars and ns.db.savedCVars[name]
					if saved ~= nil then yours[name] = saved else yours[name] = CVar(name) end
				end
				SetCine(true)
				ReadHidden(r, "1 CineMode on, UI up")
				ns.ToggleUI()
				if not r:Verdict(not UIParent:IsShown(), "the UI hidden as by our key") then return end
				ReadHidden(r, "2 CineMode on, UI hidden")
				local ok, err = InWorld(false)
				r:Log(("SetInWorldUIVisibility(false): ok %s %s"):format(tostring(ok), tostring(err)))
				ReadHidden(r, "3 CineMode on, UI hidden, in-world UI off")
				-- (Hidden afresh, so the next ones are without it.)
				ns.BringBackUI()
				r:Sleep(1)
				ns.ApplyCVarSet(PLATES_OFF, true)
				ns.ToggleUI()
				ReadHidden(r, "4 CineMode on, UI hidden, pet plates off")
				ns.ApplyCVarSet(PLATES_OFF, false)
				SetCine(false)
				ReadHidden(r, "5 CineMode off, UI hidden, as yours")
				-- Runs q6ee0, qeafd, q837c: with CineMode off the game's own names stayed up
				-- over a hidden UI, the in-world call hid none, the name settings at 0 hid
				-- all. Built in HideUI.lua (NAMES_OFF): our key holds them at 0 while hidden.
				-- So here, with CineMode off: held at 0 now, and yours back as the UI is.
				local held, bad = true, {}
				for _, name in ipairs(ALL_NAMES) do
					local now = CVar(name)
					if now ~= "?" and tostring(now) ~= "0" then held, bad[#bad + 1] = false, name .. "=" .. tostring(now) end
				end
				r:Verdict(held, "every name setting held at 0 over the hidden UI, CineMode off"
					.. (#bad > 0 and (" (not: " .. table.concat(bad, " ") .. ")") or ""))
				r:Verdict(ns.HIDE_UI_NAMES_OFF and ns.HIDE_UI_NAMES_OFF.active == true, "the key's name set is on")
				HiddenBack()
				r:Sleep(1)
				local back, off = true, {}
				for _, name in ipairs(ALL_NAMES) do
					local now = CVar(name)
					if yours[name] ~= "?" and now ~= "?" and tostring(now) ~= tostring(yours[name]) then
						back, off[#off + 1] = false, ("%s=%s (yours %s)"):format(name, tostring(now), tostring(yours[name]))
					end
				end
				r:Verdict(back, "your name settings back with the UI" .. (#off > 0 and (": " .. table.concat(off, " ")) or ""))
				r:Verdict(ns.HIDE_UI_NAMES_OFF and not ns.HIDE_UI_NAMES_OFF.active, "the key's name set let go")
				r:Verdict(UIParent:IsShown() == true, "the UI back")
			end },
		},
	})
end
