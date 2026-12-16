-- /cine debug hitaction: is UNIT_COMBAT's `action` argument ever secret for the player? (2026-12-16)
-- Question from Tools/secret-guard-review.md (Group C): Atmosphere/LowHealth.lua:2212 compares it
-- (`action ~= "WOUND" and action ~= "HEAL"`) with no secret check, on every hit or heal on you. The
-- probes never asked (UNIT_COMBAT was not among their events). A probe: it registers UNIT_COMBAT for
-- "player" exactly as LowHealth does (RegisterUnitEvent), counts per event, and runs that very compare
-- in a pcall to see whether it errors. It changes no setting (CineMode is turned on and put back).
-- Q1 action: how many events had action plain / secret, which plain words came, in a fight and out
-- Q2 compare: how many times `action ~= "WOUND" and action ~= "HEAL"` errored in a pcall (the game's answer to ~= on a secret)
-- Q3 amount: plain or secret (LowHealth guards it), unit and flag text plain or secret
-- Nothing to do but be in a dungeon and get hit (and heal yourself once if you can). Ends by itself once
-- 6 events came including a fight one, or at 90 s with any, or at "Done here". Into CinematicDB.hitActionLog.
-- Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps

local function Secret(value) return issecretvalue and issecretvalue(value) and true or false end

local active, runRef, cineWas, frame
local d = { n = 0, actionSecret = 0, actionPlain = 0, words = {}, fight = 0, outFight = 0, secretFight = 0, secretOut = 0,
	cmpErr = 0, cmpOk = 0, cmpErrText = nil, amountSecret = 0, amountPlain = 0, unitSecret = 0, flagSecret = 0, units = {} }

local function Log(text) if runRef then runRef:Log(text) end end

-- UNIT_COMBAT (unit, action, flag, amount, school), registered for "player" as LowHealth does.
local function OnEvent(_, _, unit, action, flag, amount)
	if not active then return end
	local fight = InCombatLockdown()
	d.n = d.n + 1
	if fight then d.fight = d.fight + 1 else d.outFight = d.outFight + 1 end
	local secret = Secret(action)
	if secret then
		d.actionSecret = d.actionSecret + 1
		if fight then d.secretFight = d.secretFight + 1 else d.secretOut = d.secretOut + 1 end
		if d.actionSecret == 1 then Log(("an event with a SECRET action (%s)"):format(fight and "in a fight" or "out of a fight")) end
	else
		d.actionPlain = d.actionPlain + 1
		local word = tostring(action)
		d.words[word] = (d.words[word] or 0) + 1
	end
	-- (LowHealth.lua:2212's own compare, in a pcall: the game's answer to ~= on this value)
	local ok, err = pcall(function() return action ~= "WOUND" and action ~= "HEAL" end)
	if ok then d.cmpOk = d.cmpOk + 1 else
		d.cmpErr = d.cmpErr + 1
		d.cmpErrText = d.cmpErrText or tostring(err):match("^[^\n]*")
	end
	if Secret(amount) then d.amountSecret = d.amountSecret + 1 else d.amountPlain = d.amountPlain + 1 end
	if Secret(unit) then d.unitSecret = d.unitSecret + 1 end
	if Secret(flag) then d.flagSecret = d.flagSecret + 1 end
end

local function Report(r)
	local words = {}
	for word, n in pairs(d.words) do words[#words + 1] = ("%s x%d"):format(word, n) end
	table.sort(words)
	if d.n == 0 then
		r:Log("Q1 action: NOT ANSWERED, no UNIT_COMBAT arrived for the player (nobody hit or healed you)")
		return
	end
	r:Log(("Q1 action: %d events (%d in a fight, %d out): action SECRET %d (%d in a fight, %d out), plain %d: %s"):format(
		d.n, d.fight, d.outFight, d.actionSecret, d.secretFight, d.secretOut, d.actionPlain,
		#words > 0 and table.concat(words, ", ") or "-"))
	r:Log(("Q2 compare `action ~= \"WOUND\" and action ~= \"HEAL\"` in a pcall: ok %d, ERROR %d%s"):format(d.cmpOk, d.cmpErr,
		d.cmpErrText and (" (" .. d.cmpErrText .. ")") or ""))
	r:Log(("Q3 amount plain %d secret %d; unit secret %d; flag text secret %d"):format(d.amountPlain, d.amountSecret,
		d.unitSecret, d.flagSecret))
	r:Log(d.fight == 0 and "NOT ANSWERED for a fight: every event was out of a fight" or "a fight was seen")
end

local function Off()
	active = false
	if frame then frame:UnregisterAllEvents() end
end

local MAX_SECONDS, WANT_EVENTS = 90, 6
ns.HitAction = { OnEvent = OnEvent, data = d }

ns.TestKit.Define({
	name = "hitaction",
	key = "hitAction",
	title = "UNIT_COMBAT action argument: secret or plain",
	about = "whether UNIT_COMBAT's action argument for the player is ever secret (LowHealth compares it); counts only, changes nothing",
	needs = "a dungeon, and be hit by a mob (heal yourself once if you can); about 1 minute",
	gamepad = false,
	cineMode = true, -- (the test turns CineMode on itself and back)
	putBack = function(extra)
		Off()
		if type(extra) == "table" and type(extra.cineWas) == "boolean" and ns.IsCineModeOn and ns.IsCineModeOn() ~= extra.cineWas
			and _G.Cinematic_ToggleCineMode then
			pcall(_G.Cinematic_ToggleCineMode)
		end
		return "hit action listener off, CineMode as it was"
	end,
	context = function()
		return ("hit action: CineMode %s, instance %s"):format(tostring(ns.IsCineModeOn and ns.IsCineModeOn()),
			tostring(select(2, IsInInstance())))
	end,
	steps = {
		{ key = "hit", title = "get hit in a dungeon", run = function(r)
			if ns.isRetail then return r:Skip("Forever probe: the question is Forever's") end
			for key in pairs(d.words) do d.words[key] = nil end
			for key, value in pairs(d) do if type(value) == "number" then d[key] = 0 end end
			d.cmpErrText = nil
			if not Steps.Need(r, "instance", { kind = "dungeon", ask = "Go into a dungeon. It goes on by itself once you are in." }) then
				return r:Skip("you couldn't go into a dungeon")
			end
			cineWas = ns.IsCineModeOn and ns.IsCineModeOn() and true or false
			if not Steps.Cine(r, true, { keep = "cineWas" }) then return end
			runRef, active = r, true
			if not frame then
				frame = CreateFrame("Frame")
				frame:SetScript("OnEvent", OnEvent)
			end
			pcall(frame.RegisterUnitEvent, frame, "UNIT_COMBAT", "player")
			local began = GetTime()
			r:Log(("collecting. instance type %s, CineMode %s"):format(tostring(select(2, IsInInstance())), tostring(ns.IsCineModeOn())))
			local live = C_Timer.NewTicker(1, function()
				if ns.TestKit.Running() ~= r or r.stopped then return end
				r:Sub(("%d s in: %d hit/heal events (%d in a fight). Ends at %d events with a fight one, or %d s."):format(
					math.floor(GetTime() - began), d.n, d.fight, WANT_EVENTS, MAX_SECONDS))
			end)
			r:WaitFor("Get hit by a mob (and heal yourself once if you can). The line under this shows how many events came. Nothing is changed.",
				{ check = function()
					return (d.n >= WANT_EVENTS and d.fight > 0) or (GetTime() - began >= MAX_SECONDS and d.n > 0)
				end, buttons = { "Done here" } })
			live:Cancel()
			Off()
			Report(r)
			r:Verdict(d.n > 0, ("UNIT_COMBAT events arrived (%d)"):format(d.n))
			Steps.Cine(r, cineWas)
		end },
	},
})
