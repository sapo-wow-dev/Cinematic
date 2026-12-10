-- /cine debug secreterror: an error whose text is a secret (Forever: another
-- addon's or the game's, relayed by BugGrabber) once made our error catcher
-- read it, "attempt to index local 'text' (a secret string value)" at
-- Diagnostics.lua IsOurs, a warning in the dev box (2026-11-20, x3).
-- A kit test (Dev/TestKit.lua), hands off, one go:
--   1 make     a secret string, from your power (mana is secret on Forever,
--              even out of a fight); none on this client = SKIP, nothing to test
--   2 ours     the "is this error ours" check given it: no error, "no" (PASS/FAIL)
--   3 report   recording it as an error: no error, logged under a plain stand-in
--              text (PASS/FAIL)
-- Into CinematicDB.secretErrorTestLog. Dev copy only.
local _, ns = ...

local secret -- (step 1's, for steps 2 and 3)

-- A secret string made from a secret power value, or nil.
local function MakeSecret()
	if not issecretvalue then return nil end
	for _, kind in ipairs({ 0, 1, 3, 6 }) do -- (mana, rage, energy, runic power)
		local ok, value = pcall(UnitPower, "player", kind)
		if ok and issecretvalue(value) then
			local fine, text = pcall(function() return "Interface/AddOns/Other/Thing.lua:1: " .. value end)
			if fine and issecretvalue(text) then return text end
			fine, text = pcall(tostring, value)
			if fine and issecretvalue(text) then return text end
		end
	end
end

local function NoSecret(r)
	return r:Skip("no secret string to be had here (no secret power value): nothing to test")
end

ns.TestKit.Define({
	name = "secreterror",
	key = "secretErrorTest",
	title = "Secret error text",
	about = "our error catcher given an error whose text is a secret: no error of its own, a plain stand-in line",
	files = { "Diagnostics.lua" },
	steps = {
		{ key = "make", title = "a secret string", handsOff = true, run = function(r)
			r:Log(("in a fight %s"):format(tostring(InCombatLockdown())))
			secret = MakeSecret()
			if not secret then return NoSecret(r) end
			r:Pass("made one from a secret power value")
		end },
		{ key = "ours", title = "is it ours", handsOff = true, run = function(r)
			secret = secret or MakeSecret()
			if not secret then return NoSecret(r) end
			local ok, ours = pcall(ns.ErrorTextIsOurs, secret)
			r:Verdict(ok and ours == false, ("check %s, answer %s (no error, false wanted)"):format(
				ok and "ran" or "ERRORED: " .. tostring(ours), ok and tostring(ours) or "-"))
		end },
		{ key = "report", title = "recorded as an error", handsOff = true, run = function(r)
			secret = secret or MakeSecret()
			if not secret then return NoSecret(r) end
			local before = #(ns.db and ns.db.log or {})
			-- (An ERROR line in the log on purpose, the one this step looks for:
			-- known.lua's secreterror-test-on-purpose (accepted) knows it by this
			-- stack, so the queue's error sweep doesn't claim it.)
			local fine, err = pcall(ns.ReportError, secret, "test stack: /cine debug secreterror, on purpose", false)
			local logged
			for i = before + 1, #(ns.db and ns.db.log or {}) do
				local line = ns.db.log[i]
				if type(line) == "string" and line:find("kept secret by the game", 1, true) then logged = true end
			end
			r:Verdict(fine and logged, ("report %s, stand-in line in the log %s (no error, yes wanted)"):format(
				fine and "ran" or "ERRORED: " .. tostring(err), logged and "yes" or "no"))
			secret = nil
		end },
	},
})
