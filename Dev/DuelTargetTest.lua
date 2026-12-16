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
		plate and (ns.TestSteps.UnitOf(plate) or "?") or "NONE", tostring(CineOn()), tostring(InCombatLockdown())) }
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

-- /cine debug cinereturn: does CineMode coming back drop frames near other
-- players, and is it Duel Vision's doing (bug B58, a player on v2.1.56:
-- "massive frame drops/stutters every 15 seconds")? Since 932d8a3c Duel
-- Vision, on by default, asks for every friendly player's plate and bars in
-- CineMode outside cities; before, it only kept on what was on already.
-- Ledger: Tools/tests/cinemode-return-hitch.md. Steps:
--   1 place   waits till duels are watched here and 3 or more players' plates
--             are up (outside a city, near people), then hands off
--   2 back    CineMode off 2 s and on 4 s, 12 times (3 rounds of the 4 ways:
--             Duel Vision on / off, Emote Vision as yours / off), every frame
--             timed: the slowest, when it came, ours in it, plates added, the
--             friendly plate settings held. FAIL: Duel Vision's returns have
--             a slowest frame 15 ms or more over those without it
--   3 rest    35 s in CineMode, your settings, hands off: every frame over
--             33 ms with its time, so one that comes every 15 s shows
-- Cost: one OnUpdate and two plate events, only while it measures. Into
-- CinematicDB.cineReturnLog.
do
	local OFF_SECONDS, ON_SECONDS, ROUNDS, REST_SECONDS = 2, 4, 3, 35
	local SLOW, HITCH, NEAR = 33, 15, 3 -- ms, ms, players
	local WAYS = {
		{ name = "duel on, emote yours", duel = true },
		{ name = "duel off, emote yours", duel = false },
		{ name = "duel on, emote off", duel = true, emoteOff = true },
		{ name = "duel off, emote off", duel = false, emoteOff = true },
	}

	local m -- what's being measured: { at, frames, sum, added, slow = { { t, ms, ours } } }
	local meter = CreateFrame("Frame")
	meter:Hide()
	meter:SetScript("OnEvent", function() if m then m.added = m.added + 1 end end)
	local function Frame(_, elapsed)
		if not m then return end
		local ms = elapsed * 1000
		m.frames, m.sum = m.frames + 1, m.sum + ms
		if InCombatLockdown() then m.fight = true end
		if ms > m.worst then
			m.worst, m.worstAt = ms, GetTime() - m.at
			m.worstOurs = ns.ProfileGameMetric and ns.ProfileGameMetric("addon", "LastTime") or nil
		end
		if ms > SLOW then
			m.over = m.over + 1
			if #m.slow < 60 then m.slow[#m.slow + 1] = ("%.1f s %.0f ms"):format(GetTime() - m.at, ms) end
		end
	end
	ns.SetOnUpdate(meter, Frame)
	ns.cineReturnMeter = Frame -- (Tools/offline/cinereturnkit.lua's pretend frames)
	local function Start()
		m = { at = GetTime(), frames = 0, sum = 0, worst = 0, worstAt = 0, over = 0, added = 0, slow = {} }
		meter:RegisterEvent("NAME_PLATE_UNIT_ADDED")
		meter:Show()
	end
	local function Stop()
		local was = m
		m = nil
		meter:Hide()
		meter:UnregisterAllEvents()
		return was
	end
	local function Held()
		local p = ns.plates
		return p.FRIEND_PLAYER_CVARS.active and true or false, p.FRIEND_BODY_CVARS.active and true or false
	end
	local function Line(f)
		return ("%d frames, average %.1f ms, slowest %.0f ms at %.2f s (ours by the game's profiler %s ms), over %d ms: %d, plates added %d"):format(
			f.frames, f.frames > 0 and f.sum / f.frames or 0, f.worst, f.worstAt, Say(f.worstOurs), SLOW, f.over, f.added)
	end
	local function Middle(list)
		table.sort(list)
		return list[math.ceil(#list / 2)]
	end
	-- (Two things would hide the difference, seen in the user's saved settings
	-- offline: friendly players' plates on in the game's own settings, and a
	-- Friends row asking for them. So for the run yours are plates off, names
	-- only, and the rows ask for nothing, as with the Cinema profile: what's
	-- left is Duel Vision and Emote Vision.)
	local RUN_CVARS = { nameplateShowFriendlyPlayers = "0", nameplateShowOnlyNameForFriendlyPlayerUnits = "1" }
	local rowWanted -- (ns.plates.FriendRowWanted, while the run has it answer no)
	local function Rows(off)
		if off and not rowWanted then
			rowWanted = ns.plates.FriendRowWanted
			ns.plates.FriendRowWanted = function() return false end
		elseif not off and rowWanted then
			ns.plates.FriendRowWanted, rowWanted = rowWanted, nil
		end
	end
	-- Your own value of a game setting: while one of ours holds it, the one it
	-- gives back.
	local function Yours(cvar)
		local saved = ns.db.savedCVars and ns.db.savedCVars[cvar]
		if saved ~= nil then return saved end
		return GetCVar(cvar)
	end
	local function SetYours(cvar, value)
		if ns.db.savedCVars and ns.db.savedCVars[cvar] ~= nil then
			ns.db.savedCVars[cvar] = value
		else
			pcall(SetCVar, cvar, value)
		end
	end
	local function LookAgain() -- (what wants friendly plates is kept 10 s)
		ns.plates.friendWants.at = 0
		ns.plates.seen.at = nil
	end

	ns.TestKit.Define({
		name = "cinereturn",
		key = "cineReturn",
		title = "CineMode return frame drop",
		about = "frame times as CineMode comes back near players, Duel Vision on and off",
		needs = "Outside a city, 3 or more friendly players close by (a busy village or a city's gate), out of a fight",
		cineMode = true, -- (it turns it off and on itself)
		gamepad = false,
		settings = { "duelPlates", "emoteVision" },
		cvars = { "nameplateShowFriendlyPlayers", "nameplateShowOnlyNameForFriendlyPlayerUnits", "maxFPS", "vsync" },
		files = { "Effects.lua" },
		context = function()
			return ("Duel Vision %s, Emote Vision %s, Nameplates page %s, returnDelay %s"):format(tostring(ns.db.duelPlates),
				tostring(ns.db.emoteVision), tostring(ns.db.handlePlates), tostring(ns.db.returnDelay))
		end,
		putBack = function(extra)
			Stop()
			Rows(false)
			LookAgain()
			for cvar in pairs(RUN_CVARS) do
				local was = extra["cvar_" .. cvar]
				if was ~= nil and was ~= "<nil>" then SetYours(cvar, was) end
			end
			if extra.cineWas == nil or extra.cineWas == "<nil>" then return "nothing of its own" end
			SetCine(extra.cineWas)
			return "CineMode back " .. (extra.cineWas and "on" or "off")
		end,
		steps = {
			{ key = "place", title = "near players, outside a city", run = function(r)
				r:Keep("cineWas", CineOn())
				r:Require(ns.db.handlePlates, "the Nameplates page on (Duel Vision needs it)")
				r:Require(not InCombatLockdown(), "out of a fight")
				for cvar, value in pairs(RUN_CVARS) do
					if GetCVar(cvar) ~= nil then
						r:Keep("cvar_" .. cvar, Yours(cvar))
						r:Log(("%s yours %s, %s for the run"):format(cvar, tostring(Yours(cvar)), value))
					end
				end
				SetCine(false)
				Rows(true)
				LookAgain()
				r:Sleep(2) -- (CineMode's own holds let go)
				for cvar, value in pairs(RUN_CVARS) do
					if GetCVar(cvar) ~= nil then SetYours(cvar, value) end
				end
				r:Set("duelPlates", true)
				LookAgain()
				SetCine(true)
				r:Sleep(2)
				local function Ready()
					return ns.DuelsNotWatchedWhy() == nil and (ns.TestKit.PlateCount()) >= NEAR
				end
				if not Ready() then
					r:Log(("not yet: duels %s, players' plates %d"):format(tostring(ns.DuelsNotWatchedWhy() or "watched"),
						(ns.TestKit.PlateCount())))
					r:WaitFor("Stand outside a city with 3 or more friendly players close by.", { check = Ready })
				end
				r:Verdict(Ready(), "duels watched here, 3 or more players' plates up")
			end },
			{ key = "back", title = "CineMode back 12 times", seconds = ROUNDS * #WAYS * (OFF_SECONDS + ON_SECONDS),
				run = function(r)
				r:Prompt("Hands off: stand still, CineMode goes off and on by itself.", nil,
					ROUNDS * #WAYS * (OFF_SECONDS + ON_SECONDS), nil, true)
				local emoteWas = ns.db.emoteVision
				local worst, held, spoiled = { {}, {}, {}, {} }, {}, 0
				for round = 1, ROUNDS do
					for step = 1, #WAYS do
						-- (Each round starts one way later: the crowd moving doesn't favor one.)
						local which = (step + round - 2) % #WAYS + 1
						local way = WAYS[which]
						SetCine(false)
						r:Set("duelPlates", way.duel)
						if way.emoteOff then r:Set("emoteVision", false) else r:Set("emoteVision", emoteWas) end
						r:Sleep(OFF_SECONDS)
						local beforePlayers, beforeBody = Held()
						LookAgain()
						Start()
						SetCine(true)
						r:Sleep(ON_SECONDS)
						local f = Stop()
						local players, body = Held()
						local up, npcs = ns.TestKit.PlateCount()
						r:Log(("round %d %s: %s; held players %s>%s bars %s>%s; plates up %d players %d NPCs; duels %s%s"):format(
							round, way.name, Line(f), tostring(beforePlayers), tostring(players), tostring(beforeBody),
							tostring(body), up, npcs, tostring(ns.DuelsNotWatchedWhy() or "watched"), f.fight and "; A FIGHT" or ""))
						if #f.slow > 0 then r:Log("slow frames: " .. table.concat(f.slow, ", ")) end
						if f.fight or not CineOn() or f.frames == 0 then
							spoiled = spoiled + 1
						else
							worst[which][#worst[which] + 1] = f.worst
							held[which] = (players and "plates" or "") .. (body and "+bars" or "")
						end
					end
				end
				r:Set("duelPlates", true)
				r:Set("emoteVision", emoteWas)
				LookAgain()
				r:Verdict(spoiled == 0, ("every return measured, none in a fight (%d spoiled)"):format(spoiled))
				for pair = 1, 3, 2 do
					local on, off = worst[pair], worst[pair + 1]
					local label = pair == 1 and "Emote Vision yours" or "Emote Vision off"
					if #on < 2 or #off < 2 then
						r:Skip(label .. ": too few returns to compare")
					elseif held[pair] == held[pair + 1] then
						r:Skip(("%s: the same plates held with Duel Vision on and off (%s): nothing to compare, middle slowest frame %.0f and %.0f ms")
							:format(label, held[pair] == "" and "none" or held[pair], Middle(on), Middle(off)))
					else
						local a, b = Middle(on), Middle(off)
						r:Verdict(a - b < HITCH, ("%s: the return's slowest frame (middle of %d) %.0f ms with Duel Vision (%s), %.0f ms without (%s)")
							:format(label, #on, a, held[pair], b, held[pair + 1] == "" and "none" or held[pair + 1]))
					end
				end
			end },
			{ key = "rest", title = "standing still in CineMode", seconds = REST_SECONDS + 4, run = function(r)
				r:Prompt("Hands off: standing still in CineMode.", nil, REST_SECONDS + 4, nil, true)
				SetCine(true)
				r:Sleep(4) -- (the return's own frames left out)
				Start()
				r:Sleep(REST_SECONDS)
				local f = Stop()
				r:Log("at rest: " .. Line(f))
				r:Log("slow frames: " .. (#f.slow > 0 and table.concat(f.slow, ", ") or "none"))
				r:Verdict(f.frames > 0 and not f.fight, "35 s at rest measured, no fight (its slow frames are listed above, not judged)")
			end },
		},
	})
end
