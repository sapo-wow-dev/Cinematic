-- /cine debug vitalsflash: while Vitals Vision is on, the game's "Do Not
-- Flash Screen at Low Health" (doNotFlashLowHealthWarning) is ticked, so the
-- game's red flash never shows under ours; off, at logout and on a stop,
-- yours comes back (asked for 2026-11-30, Atmosphere/LowHealth.lua).
--
-- A kit test: hands off, about 10 s, no fight needed. Steps:
--   1 on       yours unticked, Vitals on: ticked, yours saved (PASS/FAIL)
--   2 off      Screen edges off: yours back (PASS/FAIL)
--   3 follow   yours ticked + Replace game's setting on: the edges stay off
--              and nothing is held; that tick off: held over yours (PASS/FAIL)
--   4 untick   held, then you untick it (a plain SetCVar, as the game's
--              settings do): yours wins and stays (PASS/FAIL)
--   5 logout   held, then the logout handler: yours back, nothing left saved
--              (PASS/FAIL)
--   6 outside  Allow outside CineMode off, CineMode off: let go (PASS/FAIL)
-- Your tick and every setting as they were at the end. Into
-- CinematicDB.vitalsFlashTestLog. Dev copy only.
local _, ns = ...

local CVAR = "doNotFlashLowHealthWarning"

local function CVar()
	local ok, value = pcall(GetCVar, CVAR)
	return ok and value or nil
end
local function Set() return ns.VITALS_GAME_FLASH_OFF end
local function Saved() return ns.db.savedCVars and ns.db.savedCVars[CVAR] end
local function State(r, label)
	r:Log(("%s: game tick %s, held by us %s, yours saved %s, yours reads no flash %s, Vitals on %s, edges %s, follow %s"):format(
		label, tostring(CVar()), tostring(Set() and Set().active or false), tostring(Saved()),
		tostring(ns.GameLowHealthFlashOff and ns.GameLowHealthFlashOff()), tostring(ns.Setting(ns.VITALS_HEALTH_TAB)),
		tostring(ns.db.lowHealthEdges), tostring(ns.db.lowHealthFollowGame)))
end
-- Settled now (as a page's tick does), not at the next once-a-second check.
local function Settle(r)
	ns.RefreshLowHealth()
	r:Sleep(0.3)
end
-- Nothing of ours holding it, and yours written as the game's own.
local function Yours(value)
	if Set() and Set().active then ns.ApplyCVarSet(Set(), false) end
	ns.db.savedCVars[CVAR] = nil
	SetCVar(CVAR, value)
end
-- Vitals Vision on, with every switch above its Health tab.
local function VitalsOn(r)
	r:Set("lowHealth", true)
	r:Set(ns.VITALS_HEALTH_TAB, true)
	r:Set("outsideCineVitals", true)
	r:Set("lowHealthEdges", true)
end

ns.TestKit.Define({
	name = "vitalsflash",
	key = "vitalsFlashTest",
	title = "Vitals Vision: the game's low health flash",
	about = "while Vitals Vision is on, the game's Do Not Flash Screen at Low Health is ticked; yours back when off and at logout; hands off",
	gamepad = false,
	settings = { "lowHealth", "tabOn:VitalsVision:health", "outsideCineVitals", "lowHealthEdges", "lowHealthFollowGame" },
	cvars = { CVAR },
	files = { "Atmosphere/LowHealth.lua", "Core.lua" },
	setup = function(r)
		r:Keep("yours", CVar() or false)
		r:Keep("saved", Saved() or false)
		r:Log(("your tick %s (saved %s), held %s"):format(tostring(CVar()), tostring(Saved()),
			tostring(Set() and Set().active or false)))
	end,
	putBack = function(extra)
		if Set() and Set().active then ns.ApplyCVarSet(Set(), false) end
		local yours = extra.saved or extra.yours
		if yours and CVar() ~= nil then
			ns.db.savedCVars[CVAR] = nil
			if CVar() ~= yours then SetCVar(CVAR, yours) end
		end
		if ns.RefreshLowHealth then ns.RefreshLowHealth() end
		return "your tick back to " .. tostring(yours) .. " (held again at once if Vitals is on)"
	end,
	steps = {
		{ key = "on", title = "Vitals on: ticked", run = function(r)
			if CVar() == nil then return r:Skip("this client has no Do Not Flash setting") end
			if not Set() then return r:Fail("LowHealth.lua made its set (ns.VITALS_GAME_FLASH_OFF)") end
			Yours("0")
			r:Set("lowHealthFollowGame", true)
			VitalsOn(r)
			Settle(r)
			State(r, "on, yours unticked")
			r:Verdict(ns.Setting(ns.VITALS_HEALTH_TAB) and true or false, "Vitals Vision's Health tab reads on")
			r:Verdict(CVar() == "1", "the game's tick is ticked (no game flash)")
			r:Verdict(Saved() == "0", "yours (unticked) saved to put back")
			r:Verdict(ns.GameLowHealthFlashOff() == false, "Replace game's setting reads yours, not ours (edges stay on)")
		end },
		{ key = "off", title = "Vitals off: yours back", run = function(r)
			if CVar() == nil then return r:Skip("no setting") end
			r:Set("lowHealthEdges", false)
			Settle(r)
			State(r, "edges off")
			r:Verdict(CVar() == "0", "yours back (unticked)")
			r:Verdict(not Set().active and Saved() == nil, "let go, nothing left saved")
		end },
		{ key = "follow", title = "yours ticked, followed", run = function(r)
			if CVar() == nil then return r:Skip("no setting") end
			Yours("1")
			VitalsOn(r)
			r:Set("lowHealthFollowGame", true)
			Settle(r)
			State(r, "yours ticked, followed")
			r:Verdict(not Set().active, "not held (the edges are off by your tick)")
			r:Verdict(CVar() == "1", "yours stays ticked")
			r:Set("lowHealthFollowGame", false)
			Settle(r)
			State(r, "yours ticked, not followed")
			r:Verdict(Set().active and CVar() == "1" and Saved() == "1", "held, yours (ticked) saved")
			r:Set("lowHealthEdges", false)
			Settle(r)
			r:Verdict(CVar() == "1" and not Set().active, "off: yours (ticked) back")
		end },
		{ key = "untick", title = "you untick it while held", run = function(r)
			if CVar() == nil then return r:Skip("no setting") end
			Yours("0")
			VitalsOn(r)
			Settle(r)
			r:Verdict(CVar() == "1", "held")
			SetCVar(CVAR, "0") -- (as the game's settings write it)
			r:Sleep(0.2)
			Settle(r)
			State(r, "you unticked it")
			r:Verdict(CVar() == "0", "yours wins: stays unticked")
			r:Verdict(Saved() == nil, "nothing saved to put back")
			r:Sleep(1.3) -- (past the once-a-second check)
			r:Verdict(CVar() == "0", "the once-a-second check didn't tick it again")
			r:Set("lowHealthEdges", false)
			Settle(r)
			r:Verdict(CVar() == "0", "off: still yours")
			r:Set("lowHealthEdges", true)
			Settle(r)
			r:Sleep(1.3)
			r:Verdict(CVar() == "0" and not Set().active, "on again: still yours for the session (not ticked over it)")
			ns.vitalsFlashYours = false -- (for the next steps: as after a /reload)
		end },
		{ key = "logout", title = "logging out", run = function(r)
			if CVar() == nil then return r:Skip("no setting") end
			Yours("0")
			VitalsOn(r)
			Settle(r)
			r:Verdict(CVar() == "1", "held")
			ns.VitalsFlashLetGo()
			State(r, "after the logout handler")
			r:Verdict(CVar() == "0" and Saved() == nil, "yours back before the game saves it, nothing left saved")
		end },
		{ key = "outside", title = "held to CineMode, CineMode off", run = function(r)
			if CVar() == nil then return r:Skip("no setting") end
			if ns.lastCinematic then return r:Skip("CineMode is on") end
			Yours("0")
			VitalsOn(r)
			Settle(r)
			r:Verdict(CVar() == "1", "held")
			r:Set("outsideCineVitals", false)
			Settle(r)
			State(r, "Allow outside CineMode off")
			r:Verdict(CVar() == "0" and not Set().active, "Vitals off out of CineMode: yours back")
		end },
	},
})
