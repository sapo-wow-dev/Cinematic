-- /cine debug kitparts (dev copy only): the test steps library (Dev/TestSteps.lua)
-- proven in the game itself, in about a minute with nothing to do but be out
-- of a fight. Offline twin: Tools/offline/teststeps.lua. Run it before trusting
-- a new step in a long test: a part that fails here fails there.
--   cine   Steps.Cine on, then off: the game's own state follows each time
--   world  Steps.Need outOfFight meets at once out of a fight; the crowd read
--          sees real plates (plates, reachable, players add up) without waiting
--   watch  Steps.WatchParts over the plates there are: runs, counts looks
--   secret Steps.Num / Gap / Show on a number this client keeps secret (your
--          health: "secret/2116" in the context line on WoW Forever), no
--          arithmetic error; Steps.Together on two times
local _, ns = ...
local Steps = ns.TestSteps

ns.TestKit.Define({
	name = "kitparts",
	key = "kitPartsTest",
	title = "Test steps library",
	about = "the shared test steps (Dev/TestSteps.lua) in the game: CineMode on and off, the world waits, the plate watch",
	needs = "Out of a fight",
	gamepad = false,
	steps = {
		{ key = "cine", title = "CineMode on and off", run = function(r)
			if not Steps.Cine(r, true) then return end
			r:Verdict(ns.IsCineModeOn() and ns.lastCinematic and true or false, "on: the switch and the game's state agree")
			if not Steps.Cine(r, false) then return end
			r:Verdict(not ns.IsCineModeOn() and not ns.lastCinematic, "off: the switch and the game's state agree")
		end },
		{ key = "world", title = "the world waits", run = function(r)
			if not Steps.Need(r, "outOfFight") then return r:Skip("you couldn't leave the fight") end
			r:Verdict(not InCombatLockdown(), "outOfFight met means out of a fight")
			local _, line, info = Steps.Read("crowd", { part = function() return false end, partName = "nothing" })
			r:Log("crowd read: " .. tostring(line))
			r:Verdict(info.reach <= info.plates and info.players <= info.reach,
				("crowd counts add up (%d plates, %d reachable, %d players)"):format(info.plates, info.reach, info.players))
			local unit = info.plates > 0 and Steps.UnitOf(C_NamePlate.GetNamePlates()[1])
			if info.plates > 0 then r:Verdict(unit and true or false, ("a plate's unit is found (%s)"):format(tostring(unit))) end
		end },
		{ key = "watch", title = "the plate watch", run = function(r)
			local spec = { share = function() return 1 end, parts = function(plate, fn)
				if plate.UnitFrame and ns.Reachable(plate.UnitFrame) then fn("unit frame", plate.UnitFrame) end
			end }
			local ok = Steps.WatchParts(r, spec, "plate watch", 2, nil, nil, false)
			r:Log("watch ran: " .. tostring(ok) .. " (a pass or a fail by what it saw is fine; an error is not)")
		end },
		{ key = "secret", title = "secret numbers and 'together' as numbers", handsOff = true, run = function(r)
			-- (Your health is secret on WoW Forever, out of a fight too: the context line's
			-- "health secret/2116". Where it isn't, the same calls are checked on plain numbers.)
			local a, b = UnitHealth("player"), UnitHealthMax("player")
			local secret = issecretvalue and (issecretvalue(a) or issecretvalue(b)) or false
			r:Log(("health %s, max %s, secret %s"):format(Steps.Show(a), Steps.Show(b), tostring(secret)))
			local ok, gap = pcall(Steps.Gap, a, b)
			r:Verdict(ok and (secret and gap == nil or gap ~= nil), ("Steps.Gap: no error, %s"):format(secret and "nil for a secret" or "a number"))
			r:Verdict(secret and Steps.Num(a) == nil or (not secret and Steps.Num(a) ~= nil), "Steps.Num: nil for a secret, the number otherwise")
			local i, j, g = Steps.Together({ { born = 10 }, { born = 10.2 } }, 0.3)
			r:Verdict(i == 1 and j == 2 and math.abs(g - 0.2) < 1e-6, Steps.TogetherLine(i, j, g, 0.3))
			local n, _, _, closest = Steps.Together({ { born = 10 }, { born = 11.3 } }, 0.3)
			r:Verdict(n == nil and closest and math.abs(closest - 1.3) < 1e-6, Steps.TogetherLine(n, nil, nil, 0.3, closest))
		end },
	},
})
