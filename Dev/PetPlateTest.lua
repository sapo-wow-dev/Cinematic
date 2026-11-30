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
