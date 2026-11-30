-- /cine debug dueltarget: a duelist you have targeted keeps a whole plate
-- while the Target section's Nameplates row (Your Target) hides your target's
-- plate (user, Forever 2026-11-20: after a fight, one duelist's plate showed
-- empty, every part held at 0 under a name-only look). Friendly players near
-- you, a city is best. Per read: the plate's alpha, its body share (the parts
-- other than the name), the fade's own account, the duel level, Your Target's
-- hold, and its parts' alphas.
--
-- A kit test (Dev/TestKit.lua), into CinematicDB.duelTargetLog. Steps:
--   1 duels    CineMode on, pretend duels on (hands off)
--   2 target   you target a player with a duel border; read once it has
--              faded fully in (PASS / FAIL: a plate there, whole)
--   3 hide     Your Target hiding your target's plate, 3 s to settle, a
--              read and a screenshot (PASS / FAIL: the hide on, the plate
--              still whole; hands off)
--   4 letgo    the hide let go, 3 s, a read (PASS / FAIL: whole)
-- CineMode and pretend duels put back as they were (the kit's putBack).
-- Dev copy only.
local _, ns = ...

local SETTLE = 3

local function Known(value)
	return not (issecretvalue and issecretvalue(value))
end
local function Say(value)
	if value == nil then return "nil" end
	if not Known(value) then return "secret" end
	if type(value) == "number" then return ("%.2f"):format(value) end
	return tostring(value)
end
local function CineOn() return ns.IsCineModeOn and ns.IsCineModeOn() and true or false end
local function SetCine(on)
	if not (ns.IsCineModeOn and Cinematic_ToggleCineMode) then return end
	if CineOn() ~= on then Cinematic_ToggleCineMode() end
end
local function TargetPlate()
	local get = C_NamePlate and C_NamePlate.GetNamePlateForUnit
	local ok, plate = pcall(get, "target")
	return ok and plate or nil
end
local function Alpha(frame)
	if not frame then return nil end
	local ok, value = pcall(frame.GetAlpha, frame)
	return ok and Known(value) and value or nil
end

-- One read of your target's plate.
local function Read(r, label)
	local plate = TargetPlate()
	local facts = { label = label, plate = plate ~= nil }
	local parts = { ("%s: target %s, plate %s, CineMode %s, combat %s"):format(label, Say(UnitName("target")),
		plate and (plate.namePlateUnitToken or "?") or "NONE", tostring(CineOn()), tostring(InCombatLockdown())) }
	if plate and plate.UnitFrame then
		local frame = plate.UnitFrame
		facts.alpha = Alpha(frame)
		facts.body = frame.cinematicBodyAlpha -- (nil: the whole plate at its alpha)
		facts.health = Alpha(frame.HealthBarsContainer or frame.healthBar)
		facts.duel, facts.held, facts.holdLevel = ns.DuelTargetState(plate)
		parts[#parts + 1] = ("frame alpha %s, body %s, health part %s, duel level %s, Your Target holding it %s (level %s)")
			:format(Say(facts.alpha), Say(facts.body), Say(facts.health), Say(facts.duel), tostring(facts.held),
			Say(facts.holdLevel))
		local unit = plate.namePlateUnitToken or frame.unit
		if ns.DescribePlateNameKept and unit then
			local ok, text = pcall(ns.DescribePlateNameKept, unit, plate)
			parts[#parts + 1] = "fade: " .. (ok and tostring(text) or ("error " .. tostring(text)))
		end
		if ns.DescribePlateParts then
			local ok, text = pcall(ns.DescribePlateParts, frame)
			parts[#parts + 1] = "parts: " .. (ok and tostring(text) or ("error " .. tostring(text)))
		end
	end
	r:Log(table.concat(parts, " | "))
	return facts, plate
end

local function Whole(facts)
	return facts and facts.plate and (facts.alpha or 0) >= 0.99 and facts.body == nil
		and (facts.health == nil or facts.health >= 0.99)
end

local function DuelTarget()
	local plate = TargetPlate()
	return plate and (ns.DuelTargetState(plate) or 0) >= 1
end

ns.TestKit.Define({
	name = "dueltarget",
	key = "duelTarget",
	title = "Duel target check",
	about = "a duelist you target keeps a whole plate while Your Target hides it",
	needs = "Friendly players near you (a city is best), out of a fight",
	cineMode = true, -- (step 1 turns it on: the hide is CineMode's)
	files = { "Effects.lua" },
	context = function()
		return ("Duel Vision %s, pretend duels here %s"):format(tostring(ns.Setting and ns.Setting("duelPlates")),
			tostring(ns.ToggleDuelTest ~= nil))
	end,
	putBack = function(extra)
		ns.testTargetHeldDown = nil
		local said = {}
		if extra.duelsWereOn == false and ns.ToggleDuelTest then
			local on = ns.ToggleDuelTest()
			if on then ns.ToggleDuelTest() end -- (it was ours: off again)
			said[#said + 1] = "pretend duels off"
		end
		if extra.cineWas ~= nil and extra.cineWas ~= "<nil>" then
			SetCine(extra.cineWas)
			said[#said + 1] = "CineMode " .. (extra.cineWas and "on" or "off")
		end
		return #said > 0 and table.concat(said, ", ") or "nothing to put back"
	end,
	steps = {
		{ key = "duels", title = "CineMode on, pretend duels on", handsOff = true, run = function(r)
			if not (ns.ToggleDuelTest and ns.DuelTargetState) then
				return r:Fail("this copy has no pretend duels (ns.ToggleDuelTest, ns.DuelTargetState)")
			end
			r:Keep("cineWas", CineOn())
			SetCine(true)
			-- (Pretend duels on: turned on here, or already on from /cine debug duels test.)
			local on, why = ns.ToggleDuelTest(900)
			if not on then
				r:Keep("duelsWereOn", true)
				_, why = ns.ToggleDuelTest(900)
			else
				r:Keep("duelsWereOn", false)
			end
			r:Log("pretend duels on" .. (why and (", not shown now: " .. why) or ""))
			r:Verdict(CineOn(), "CineMode on for the run")
		end },
		{ key = "target", title = "a duelist targeted", run = function(r)
			-- (Waits for your target to be a duelist whose plate has faded fully in.)
			r:WaitFor("Target a player with a duel border.", { check = DuelTarget })
			r:Sleep(1)
			local before = Read(r, "duelist targeted")
			r:Verdict(before.plate, "your target's plate there, a duelist's")
			r:Verdict(Whole(before), "the duelist's plate whole before the hide")
		end },
		{ key = "hide", title = "Your Target hiding your target's plate", seconds = SETTLE + 4, run = function(r)
			r:Prompt("Hiding your target's plate: hands off, keep your target.", nil, SETTLE + 4, nil, true)
			ns.testTargetHeldDown = true
			r:Sleep(SETTLE)
			local hidden, plate = Read(r, "Your Target hiding it")
			r:Shot("the hide on", plate and { behind = plate } or nil)
			-- (Proof the hide was on: else the next verdict proves nothing.)
			r:Verdict(hidden.held == true and (hidden.holdLevel or 1) <= 0.01,
				"Your Target holding your target's plate down to 0 (the hide that emptied it)")
			r:Verdict(Whole(hidden), "the duelist's plate still whole with Your Target hiding it (was: body 0, parts 0)")
		end },
		{ key = "letgo", title = "the hide let go", seconds = SETTLE, handsOff = true, run = function(r)
			ns.testTargetHeldDown = nil
			r:Sleep(SETTLE)
			local after = Read(r, "hide let go")
			r:Verdict(Whole(after), "the duelist's plate whole with the hide let go")
		end },
	},
})
