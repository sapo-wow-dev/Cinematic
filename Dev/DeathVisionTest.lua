-- /cine debug deathtest: one run checking the Death Vision page (2026-11-19,
-- a player couldn't find the corpse-run vignette's settings), about 1.5 minutes,
-- alive and out of fights. A kit test (Dev/TestKit.lua):
--   1 wiring: the page is in the Visions hub (World) with its switch, and a
--     right-click on its icon turns it off and on again.
--   2 page:   the page opens (screenshot); you close the settings.
--   3 test:   its Test as it starts (wash and edges creeping in), at full
--             (screenshot) and gone after.
--   4 sliders: Strength 30% and Edges reach in 50% (screenshot), then Stop
--             ends it early.
--   5 off:    with the page off, Test shows nothing.
--   6 death:  a pretend death brings it with the death camera (screenshot);
--             the page off mid-death clears it. SKIP with the death camera off.
-- Your settings are put back after (the kit's undo, at the next login after a
-- /reload mid-run too). Into CinematicDB.deathTestLog. Dev copy only.
local ADDON_NAME, ns = ...

local KEYS = { "deathScreen", "deathScreenStrength", "deathVignetteTime", "deathVignetteSize", "deathCorpseRun" }
local CREEP = 4      -- seconds: the edges' creep for the run (yours put back after)

local function Num(value) return type(value) == "number" and ("%.2f"):format(value) or tostring(value) end
local function State(r, label)
	local s = ns.GetCorpseDebug()
	r:Log(("%s: shown %s, wash %s, creep %s, edgeSize %s, testing %s"):format(label, tostring(s.shown), Num(s.wash),
		Num(s.creep), Num(s.edgeSize), tostring(ns.DeathVisionTesting())))
	return s
end
local function Loaded(r)
	if ns.TestDeathVision and ns.GetCorpseDebug and ns.HubPageStates then return true end
	r:Fail("Death Vision isn't loaded")
	return false
end

-- (The pretend death and a Test still running stop at the end, a cut-off run too.)
local function PutBack()
	ns.deathTestUntil = 0
	if ns.DeathVisionTesting and ns.DeathVisionTesting() then ns.TestDeathVision() end
	return "pretend death and Test stopped"
end

ns.TestKit.Define({
	name = "deathtest",
	key = "deathTest",
	title = "Death Vision",
	about = "the Death Vision page: hub wiring, its page, Test, sliders, page off, a pretend death",
	needs = "Alive, out of a fight",
	settings = KEYS,
	files = { "Atmosphere/DeathVision.lua" },
	putBack = PutBack,
	context = function()
		local okVersion, version = pcall(C_AddOns.GetAddOnMetadata, ADDON_NAME, "Version")
		return ("client %s, version %s; Death row on %s, death camera now %s, dead %s, ghost %s"):format(
			tostring(ns.CLIENT), okVersion and tostring(version) or "?",
			tostring(ns.TriggerAnyRow and ns.TriggerAnyRow("Death")), tostring(ns.DeathCinematicWanted and
			ns.DeathCinematicWanted()), tostring(ns.Flag(UnitIsDead("player"))), tostring(ns.Flag(UnitIsGhost("player"))))
	end,
	setup = function(r)
		-- (Each one's undo saved before any change: a flip writes deathScreen.)
		for _, key in ipairs(KEYS) do r:Set(key, ns.db[key]) end
	end,
	steps = {
		{ key = "wiring", title = "the menu: hub, section, switch, right-click", handsOff = true, run = function(r)
			if not Loaded(r) then return end
			if ns.MakeLazyPages then ns.MakeLazyPages("death test") end
			local found
			for _, page in ipairs(ns.HubPageStates("Visions") or {}) do
				if page.name == "Death Vision" then found = page end
			end
			r:Verdict(found ~= nil and found.section == "World" and found.hasSwitch,
				"in the Visions hub: " .. (found and ("section %s, switch %s, on %s, intro %q"):format(tostring(found.section),
				tostring(found.hasSwitch), tostring(found.on), tostring(found.intro)) or "not listed"))
			local db = ns.db
			r:Set("deathScreen", true)
			local was = db.deathScreen
			ns.FlipTabSwitch("Death Vision")
			local off = db.deathScreen
			ns.FlipTabSwitch("Death Vision")
			r:Verdict(was == true and off == false and db.deathScreen == true,
				("right-click turns it off and on: was %s, after one flip %s, after two %s"):format(tostring(was),
				tostring(off), tostring(db.deathScreen)))
			r:Set("deathScreen", true)
			r:Sleep(1)
		end },
		{ key = "page", title = "the Death Vision page", run = function(r)
			if not Loaded(r) then return end
			ns.OpenOptions("Death Vision")
			r:Sleep(2.5)
			local panel = _G.SettingsPanel
			r:Verdict(panel ~= nil and panel:IsShown(), "page opens: settings shown " .. tostring(panel and panel:IsShown()))
			r:Shot("2 page", { behind = panel })
			local at = GetTime()
			r:WaitFor("Close the settings (Esc).", { check = function() return not (panel and panel:IsShown()) end })
			r:Verdict(not (panel and panel:IsShown()), ("settings closed after %.1f sec"):format(GetTime() - at))
			r:Sleep(1.5)
		end },
		{ key = "test", title = "its Test at full: just watch", seconds = CREEP + 7, handsOff = true, run = function(r)
			if not Loaded(r) then return end
			r:Set("deathScreen", true)
			r:Set("deathScreenStrength", 1)
			r:Set("deathVignetteTime", CREEP)
			r:Set("deathVignetteSize", 0.35)
			ns.TestDeathVision()
			r:Sleep(0.6)
			local early = State(r, "3 at 0.6 sec")
			r:Sleep(CREEP)
			local s = State(r, "3 at full")
			r:Shot("3 full")
			r:Verdict(early.shown and early.creep < 0.4,
				("creeps in: at 0.6 sec shown %s, creep %s"):format(tostring(early.shown), Num(early.creep)))
			r:Verdict(s.shown and s.wash > 0.95 and s.creep > 0.95 and math.abs(s.edgeSize - 0.35) < 0.03,
				("at full: wash %s, creep %s, edgeSize %s (want 0.35)"):format(Num(s.wash), Num(s.creep), Num(s.edgeSize)))
			r:Sleep(3.7) -- (to CREEP + 7 s from its start, the shot's pauses counted: it ends at CREEP + 5)
			s = State(r, "3 after")
			r:Verdict(not s.shown and not ns.DeathVisionTesting(),
				("gone after: shown %s, testing %s, creep %s"):format(tostring(s.shown), tostring(ns.DeathVisionTesting()),
				Num(s.creep)))
		end },
		{ key = "sliders", title = "lighter, wider edges, then Stop", seconds = CREEP + 3, handsOff = true, run = function(r)
			if not Loaded(r) then return end
			r:Set("deathScreen", true)
			r:Set("deathVignetteTime", CREEP)
			r:Set("deathScreenStrength", 0.3)
			r:Set("deathVignetteSize", 0.5)
			ns.TestDeathVision()
			-- (Held on past its own end: the shot's pauses ran it close, and
			-- here only Stop may end it.)
			if ns.deathVisionTest then ns.deathVisionTest.endsAt = GetTime() + 60 end
			r:Sleep(CREEP + 0.6)
			local s = State(r, "4 at full")
			r:Shot("4 lighter, wider")
			r:Verdict(s.shown and math.abs(s.edgeSize - 0.5) < 0.03,
				("edges reach 50%%: edgeSize %s (want 0.50), wash %s"):format(Num(s.edgeSize), Num(s.wash)))
			ns.TestDeathVision() -- (Stop)
			r:Log("4: Stop")
			r:Sleep(2.4)
			s = State(r, "4 after Stop")
			r:Verdict(not s.shown and not ns.DeathVisionTesting(),
				("Stop ends it: shown %s, testing %s"):format(tostring(s.shown), tostring(ns.DeathVisionTesting())))
		end },
		{ key = "off", title = "the page off: nothing shows", seconds = 3, handsOff = true, run = function(r)
			if not Loaded(r) then return end
			r:Set("deathScreen", false)
			r:Set("deathScreenStrength", 1)
			r:Set("deathVignetteSize", 0.35)
			ns.TestDeathVision()
			r:Sleep(2.5)
			local s = State(r, "5 page off")
			r:Shot("5 page off")
			r:Verdict(not s.shown, ("page off shows nothing: shown %s, wash %s"):format(tostring(s.shown), Num(s.wash)))
			if ns.DeathVisionTesting() then ns.TestDeathVision() end
		end },
		-- (A pretend death, as /cine deathtest, so the screen comes the way it
		-- does when you die, with the death camera; then the page off
		-- mid-death clears it.)
		{ key = "death", title = "a pretend death: the camera circles you, stand still", seconds = CREEP + 6,
			handsOff = true, run = function(r)
			if not Loaded(r) then return end
			local db = ns.db
			r:Set("deathScreen", true)
			r:Set("deathScreenStrength", 1)
			r:Set("deathVignetteSize", 0.35)
			local camOn = db.enabled and db.deathOrbit and ns.TriggerAnyRow and ns.TriggerAnyRow("Death")
			if not camOn then
				return r:Skip(("death camera off (enabled %s, deathOrbit %s, Death row %s)"):format(tostring(db.enabled),
					tostring(db.deathOrbit), tostring(ns.TriggerAnyRow and ns.TriggerAnyRow("Death"))))
			end
			ns.deathTestUntil, ns.deathTestLoud = GetTime() + 12, nil
			r:Sleep(CREEP + 1)
			local s = State(r, "6 dead")
			r:Shot("6 pretend death")
			r:Verdict(s.shown and s.creep > 0.9 and ns.DeathCinematicWanted(),
				("shows when you die: death camera wanted %s, shown %s, creep %s"):format(
				tostring(ns.DeathCinematicWanted()), tostring(s.shown), Num(s.creep)))
			r:Set("deathScreen", false)
			r:Log("6: page off")
			r:Sleep(2.5)
			s = State(r, "6 page off while dead")
			r:Verdict(not s.shown, ("page off clears it: shown %s, wash %s"):format(tostring(s.shown), Num(s.wash)))
			ns.deathTestUntil = 0
			r:Sleep(2)
		end },
	},
})
