-- /cine debug offhold: one run checking CineMode's hold on the game's Show
-- Offscreen Nameplates by Settings > General's Allow offscreen nameplates in
-- CineMode (plateOffscreen; Effects.lua's ns.plates.OffscreenWhy, 2026-11-20).
-- It runs itself, out of a fight in the open world; the only thing it asks of
-- you is targeting a mob (addons can't target). A kit test (Dev/TestKit.lua),
-- each step settled SETTLE s before its checks (in a fight: it waits):
--   1 off        CineMode off, your Show Offscreen set to 0 for the run
--   2 never      Never, CineMode on (turned on by the test): stays 0
--   3 yours on   Never, your Show Offscreen set to 1 (as yours): stays 1, not
--                turned off by CineMode; then 0 again
--   4 always     Always: on (1)
--   5 auto       Auto, no target: on only if Emote Vision's cards or Heal
--                Vision want it here (says which)
--   6 enemy      you target an attackable mob: let go (0)
--   7 cleared    you clear the target: as in step 5 again
--   8 city       Auto in a city, simulated for 3 s (the place readers answer
--                "city"): off, unless your own rows take cities in
--   9 back       CineMode off: your 0 back outside it
-- Each check: PASS or FAIL with the setting, the reason and what wants it.
-- Into CinematicDB.offHoldLog. Your pick (the kit's undo), your Show
-- Offscreen and CineMode put back at the end, or at the next login after a
-- cut-off run (the kit's putBack). Dev copy only (CinematicDev.toc).
local _, ns = ...

local SETTLE = 2

local function Cine() return ns.lastCinematic and true or false end
local function SetCine(want)
	if Cine() ~= want and _G.Cinematic_ToggleCineMode then pcall(_G.Cinematic_ToggleCineMode) end
end
local function Value() return tostring(GetCVar("nameplateShowOffscreen")) end
local function Why()
	return ns.plates and ns.plates.OffscreenWhy and ns.plates.OffscreenWhy(Cine()) or nil
end
local function State()
	local wants = ns.plates and ns.plates.friendWants or {}
	return ("Show Offscreen %s; reason %s; cards want plates %s; Heal Vision plates %s; Allow offscreen %s; place %s; "
		.. "target %s (attackable %s); CineMode %s"):format(Value(), tostring(Why()), tostring(wants.plateCards),
		tostring(ns.HealVisionPlatesOn and ns.HealVisionPlatesOn()), tostring(ns.db.plateOffscreen),
		tostring(ns.PlateSuffix and ns.PlateSuffix() or "open world"), tostring(ns.Flag(UnitExists("target"))),
		tostring(ns.Flag(UnitCanAttack("player", "target"))), tostring(Cine()))
end
local function Enemy()
	return ns.Flag(UnitExists("target")) and ns.Flag(UnitCanAttack("player", "target")) and true or false
end
local function Check(r, what, ok, detail)
	r:Verdict(ok, ("%s: %s"):format(what, detail))
end
-- The Allow offscreen nameplates pick, the plate pass again at once.
local function Allow(r, choice)
	r:Set("plateOffscreen", choice)
	if ns.plates and ns.plates.seen then ns.plates.seen.at = nil end
end
-- Your Show Offscreen, set for the run (yours kept for the put back).
local function SetOffscreen(r, value, said)
	r:Keep("showOffscreen", GetCVar("nameplateShowOffscreen"))
	pcall(SetCVar, "nameplateShowOffscreen", value)
	r:Log(said)
end
-- (Auto: on exactly while a Vision wants it here, the reason says which.)
local function AutoCheck(r, what)
	local why = Why()
	Check(r, what, (why ~= nil) == (Value() == "1"),
		(why and ("on for " .. why) or "nothing here wants it (cards' rows or Heal Vision): off") .. "; " .. State())
end

-- The simulated city: the place readers the plate code and the rows go by.
local real
local function City(on)
	if on and not real then
		real = { GetPlaceType = ns.GetPlaceType, PlateSuffix = ns.PlateSuffix, GetOptionPlace = ns.GetOptionPlace }
		ns.GetPlaceType = function() return "city" end
		ns.PlateSuffix = function() return "Cities" end
		ns.GetOptionPlace = function() return "city" end
	elseif not on and real then
		ns.GetPlaceType, ns.PlateSuffix, ns.GetOptionPlace = real.GetPlaceType, real.PlateSuffix, real.GetOptionPlace
		real = nil
	end
	if ns.plates and ns.plates.seen then ns.plates.seen.at = nil end -- (the plate pass again at once)
end

-- Your Show Offscreen as it was (the end, or a cut-off run at the next
-- login), set with CineMode off so it's yours, not a hold's. (The pick:
-- the kit's undo, before this; CineMode back on after it: the kit's too.)
local function PutBack(extra)
	City(false)
	if InCombatLockdown() then return "in a fight: Show Offscreen left as it is" end
	if Cine() then SetCine(false) end
	if extra.showOffscreen ~= nil and extra.showOffscreen ~= "<nil>" then
		pcall(SetCVar, "nameplateShowOffscreen", extra.showOffscreen)
		return "your Show Offscreen " .. tostring(extra.showOffscreen)
	end
	return "nothing of its own"
end

-- One step: what it does as it starts, what it waits for (hands off: the
-- test's own doing; in a fight, paused till it ends), settled SETTLE s,
-- then its checks.
local function Step(def)
	return function(r)
		if def.start and not r.started then def.start(r) end
		r.started = nil
		local function Ready() return not InCombatLockdown() and def.ready() end
		while true do
			if not Ready() then
				r:WaitFor(InCombatLockdown() and "Paused till the fight ends." or "Setting up: hands off.",
					{ check = Ready, handsOff = true })
			end
			r:Sleep(SETTLE)
			if Ready() then break end
		end
		def.checks(r)
	end
end

-- A step that asks you first (its ask in the box till it's ready), then on
-- as Step.
local function Asked(ask, def)
	local step = Step(def)
	return function(r)
		if def.start then def.start(r) end
		r.started = true
		if not (not InCombatLockdown() and def.ready()) then
			r:WaitFor(ask, { check = function() return not InCombatLockdown() and def.ready() end })
		end
		step(r)
	end
end

local function NoEnemy() return Cine() and not Enemy() end

ns.TestKit.Define({
	name = "offhold",
	key = "offHold",
	title = "Offscreen hold",
	about = "CineMode's hold on Show Offscreen Nameplates by Allow offscreen nameplates (Never, Always, Auto)",
	needs = "Open world, out of a fight, an attackable mob near (to target)",
	cineMode = true, -- (it turns CineMode on and off itself)
	settings = { "plateOffscreen" },
	cvars = { "nameplateShowOffscreen" },
	files = { "Effects.lua", "Plates/PlateParts.lua" },
	setup = function(r)
		r:Keep("showOffscreen", GetCVar("nameplateShowOffscreen"))
		r:Log("start: " .. State())
	end,
	putBack = PutBack,
	finish = function() City(false) end,
	steps = {
		{ key = "off", title = "off outside CineMode", run = Asked("CLEAR your target (Escape) if you have one.", {
			start = function() SetCine(false) end,
			ready = function() return not Cine() and not ns.Flag(UnitExists("target")) end,
			checks = function(r)
				SetOffscreen(r, "0", "your Show Offscreen set to 0 for the run")
				Check(r, "off outside CineMode", Value() == "0", State())
			end }) },
		{ key = "never", title = "Never, CineMode on", handsOff = true, run = Step({
			start = function(r) Allow(r, "never"); SetCine(true) end,
			ready = NoEnemy,
			checks = function(r)
				Check(r, "Never: not turned on", Value() == "0" and Why() == nil, State())
			end }) },
		{ key = "yours", title = "Never, yours on", handsOff = true, run = Step({
			start = function(r) SetOffscreen(r, "1", "your Show Offscreen set to 1 (as yours)") end,
			ready = NoEnemy,
			checks = function(r)
				Check(r, "Never: yours on stays on (CineMode doesn't turn it off)", Value() == "1", State())
				pcall(SetCVar, "nameplateShowOffscreen", "0")
				r:Log("your Show Offscreen back to 0")
			end }) },
		{ key = "always", title = "Always", handsOff = true, run = Step({
			start = function(r) Allow(r, "always") end,
			ready = NoEnemy,
			checks = function(r)
				local why = Why()
				Check(r, "Always: on", Value() == "1" and why ~= nil, State())
			end }) },
		{ key = "auto", title = "Auto, no target", handsOff = true, run = Step({
			start = function(r) Allow(r, "auto") end,
			ready = NoEnemy,
			checks = function(r) AutoCheck(r, "Auto: on only where a Vision wants it") end }) },
		{ key = "enemy", title = "Auto, an attackable target", run = Asked("TARGET any attackable mob (Tab). Don't attack it.", {
			start = function(r)
				-- (Run on its own: Auto and CineMode on, as step 5 leaves them.)
				if ns.db.plateOffscreen ~= "auto" then Allow(r, "auto") end
				SetCine(true)
			end,
			ready = function() return Cine() and Enemy() end,
			checks = function(r)
				Check(r, "Auto: let go with an attackable target", Value() == "0" and Why() == nil, State())
			end }) },
		{ key = "cleared", title = "Auto, target cleared", run = Asked("CLEAR your target (Escape).", {
			ready = function() return Cine() and not ns.Flag(UnitExists("target")) end,
			checks = function(r) AutoCheck(r, "Auto: as before once the target's cleared") end }) },
		{ key = "city", title = "Auto in a city (simulated)", handsOff = true, run = Step({
			start = function() City(true) end,
			ready = NoEnemy,
			checks = function(r)
				local why = Why()
				r:Log("(simulated city) " .. State())
				Check(r, "Auto: off in a city unless your rows take cities in", (why == nil) == (Value() == "0"),
					why and ("on for " .. why .. ": your own rule or City tick takes cities in") or "off")
				local wants = ns.plates and ns.plates.friendWants or {}
				Check(r, "Emote Vision's cards don't want plates in a city", not wants.plateCards, tostring(wants.plateCards))
				City(false)
			end }) },
		{ key = "back", title = "CineMode off again", handsOff = true, run = Step({
			start = function() SetCine(false) end,
			ready = function() return not Cine() end,
			checks = function(r)
				Check(r, "your 0 back outside CineMode", Value() == "0", State())
			end }) },
	},
})
