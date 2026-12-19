-- /cine debug dotsweep: Nearby Dots with the faded minimap parked off the screen (B96, a player's log
-- 2026-12-18: "waits: the minimap is shrunk or moved away", never a sweep). Since v2.1.61 WoW Forever
-- parks it at every fade (B75) and the sweep refused to start there. Ledger: Tools/tests/dot-sweep-parked.md.
--   1 node    a dot near you: parked, the sweep runs from there, the minimap comes up, parked again after
--   2 areas   inside a quest's area, no dot: shots while the sweep holds the map at your pointer (does the
--             blue outline show there?), then the minimap up (are the areas still drawn?)
--   3 fight   inside a quest's area in a fight: does the game take the tracking switch then (no blocked
--             action, read back), and no outline at the pointer
-- Into CinematicDB.dotSweepParkTestLog. Dev copy only.
local _, ns = ...
local Kit = ns.TestKit

local function Entry()
	for _, entry in ipairs(ns.managed or {}) do
		if entry.frame == Minimap then return entry end
	end
end

local function State(r, label)
	local entry = Entry()
	local ok, state = pcall(ns.MinimapSweepState)
	r:Log(("%s: %s; parked at the park point %s; map left %s"):format(label, ok and state or "?",
		tostring(entry and ns.IsParked(entry)), tostring(Minimap:GetLeft())))
end

-- Nearby Dots on, its row on everywhere, as dotname does (a copy of the rules, put back by the kit).
local function DotsOn(r)
	r:Set("minimapNodesByCursor", true)
	local rules = {}
	for key, text in pairs(ns.db.frameRules or {}) do rules[key] = text end
	rules[ns.MINIMAP_DOTS_ROW] = "always"
	r:Set("frameRules", rules)
end

-- Waits for a sweep to be under way, noting each reason it waits on. True when one is.
local function Sweeping(r, seconds)
	local till, said = GetTime() + seconds, nil
	while GetTime() < till do
		if (ns.MinimapSweepBusy()) then return true end
		local why = ns.CursorSweepNoted()
		if why ~= said then
			said = why
			r:Log("  the sweep: " .. tostring(why or "ready"))
		end
		r:Sleep(0.1)
	end
	return false
end

local function Parked()
	local entry = Entry()
	return entry and entry.alpha == 0 and entry.parkedFullSize and ns.IsParked(entry) and true or false
end

-- Whether the Tracking menu's Track Quest POIs is on (nil: no entry).
local function QuestTracking()
	local want = Enum.MinimapTrackingFilter and Enum.MinimapTrackingFilter.QuestPOIs
	for i = 1, C_Minimap.GetNumTrackingTypes() do
		local ok, filter = pcall(C_Minimap.GetTrackingFilter, i)
		if ok and type(filter) == "table" and filter.filterID == want then
			local okInfo, info = pcall(C_Minimap.GetTrackingInfo, i)
			return okInfo and type(info) == "table" and info.active == true
		end
	end
end

-- Shots while a sweep holds the map. A sweep lasts about a second, so a shot can't wait the kit's usual
-- 1.5 s (run qb38e's three came after it): whether it still has the map is read as the shot is taken.
local atShot
local function Round(r, label, delays)
	if not Kit.dotsweepHooked then
		Kit.dotsweepHooked = true
		hooksecurefunc("Screenshot", function()
			if Kit.dotsweepAtShot then Kit.dotsweepAtShot() end
		end)
	end
	Kit.dotsweepAtShot = function()
		atShot = (ns.MinimapSweepBusy()) and { left = Minimap:GetLeft(), x = GetCursorPosition(),
			tracked = QuestTracking(), fight = InCombatLockdown() and true or false } or false
	end
	local shots, off, fought = 0, 0, 0
	for i, delay in ipairs(delays) do
		if not Sweeping(r, 30) then break end
		atShot = nil
		r:Shot(label .. ", " .. i, { before = delay })
		if atShot then
			shots = shots + 1
			if atShot.tracked == false then off = off + 1 end
			if atShot.fight then fought = fought + 1 end
			r:Log(("  %s %d: the sweep had the map (left %s, pointer x %s, Track Quest POIs %s, fight %s)"):format(label, i,
				tostring(atShot.left), tostring(atShot.x), tostring(atShot.tracked), tostring(atShot.fight)))
		else
			r:Log(("  %s %d: the sweep was over, does not count"):format(label, i))
		end
		while (ns.MinimapSweepBusy()) do r:Sleep(0.2) end
	end
	Kit.dotsweepAtShot = nil
	return shots, off, fought
end

ns.TestKit.Define({
	name = "dotsweep",
	key = "dotSweepParkTest",
	title = "Nearby Dots while the minimap is parked",
	about = "does the dot sweep run again, and does a quest area's outline show at your pointer meanwhile",
	needs = "Outdoors. Step 1: Find Minerals or Find Herbs on, a dot on your minimap. Step 2: inside a quest's blue area",
	gamepad = false,
	cineMode = true,
	files = { "UI/NodeSweep.lua", "Frames.lua" },
	settings = { "minimapNodesByCursor", "alwaysShowMinimap", "frameRules", "minimapRevealAreas", "minimapRevealTurnIns",
		"minimapRevealIcons", "minimapRevealMapPin" },
	steps = {
		{ key = "node", proven = "dotsweep run q2309: swept parked, Copper Vein brought the minimap up on its spot",
			title = "a dot near you brings the minimap up", run = function(r)
			if not ns.TestSteps.Cine(r, true) then return end
			DotsOn(r)
			r:WaitFor("Stand near an ore or herb dot (Find Minerals or Herbs on). Mouse resting on open ground. Hands off", {
				handsOff = true,
				check = function() return ns.IsGatheringTrackingOn() and Parked() end,
			})
			State(r, "before")
			local ran = Sweeping(r, 30)
			r:Verdict(ran, ran and "a sweep ran with the minimap parked" or "no sweep in 30 s")
			if not ran then return State(r, "after 30 s") end
			local up, till = false, GetTime() + 30
			while GetTime() < till and not up do
				up = Minimap:GetEffectiveAlpha() > 0.5
				r:Sleep(0.1)
			end
			State(r, "after the sweep")
			r:Verdict(up, up and "the dot brought the minimap up" or "the minimap did not come up in 30 s")
			if up then
				local entry = Entry()
				r:Verdict(entry and not ns.IsParked(entry), "up: back on its own spot")
				r:Shot("the minimap up for the dot")
			end
		end },
		{ key = "areas", title = "in a quest area: what shows at your pointer while it looks", run = function(r)
			if not ns.TestSteps.Cine(r, true) then return end
			DotsOn(r)
			-- (The quest reveals off: inside an area they hold the minimap up and no sweep runs, run q2309.)
			for _, key in ipairs({ "minimapRevealAreas", "minimapRevealTurnIns", "minimapRevealIcons", "minimapRevealMapPin" }) do
				r:Set(key, false)
			end
			r:WaitFor("Stand INSIDE a quest's blue area, Find Minerals or Herbs on. Mouse on open ground, mid screen. Hands off", {
				buttons = { "Ready" },
			})
			-- (A druid's Track Humanoids takes Find Minerals' place, and no sweep starts: run qbb96.)
			if not ns.IsGatheringTrackingOn() then
				r:WaitFor("Turn Find Minerals or Find Herbs on (another tracking replaced it). This box closes by itself", {
					check = ns.IsGatheringTrackingOn,
				})
			end
			-- (A node near holds the map up: run q52cf, Mithril 98 yd off. Passed over for this step; it runs out
			-- by itself if the test is stopped.)
			ns.devSkipDotsTill = GetTime() + 180
			local till = GetTime() + 30
			while GetTime() < till and not Parked() do r:Sleep(0.5) end
			State(r, "before")
			if not Parked() then
				r:Fail("the minimap never faded in 30 s: the line above says what held it")
				return
			end
			-- (The map up first, to compare the areas with the shot after the sweeps.)
			local tracked = QuestTracking()
			r:Log("Track Quest POIs before: " .. tostring(tracked))
			r:Set("alwaysShowMinimap", true)
			r:Sleep(3)
			r:Shot("the minimap up before the sweeps (the areas as they were)")
			r:Set("alwaysShowMinimap", false)
			local back = GetTime() + 30
			while GetTime() < back and not Parked() do r:Sleep(0.5) end
			ns.devKeepQuestTrackingTill = GetTime() + 60
			local control = Round(r, "control, switch off", { 0.1, 0.3, 0.5, 0.1 })
			ns.devKeepQuestTrackingTill = nil
			r:Verdict(control > 0, control .. " control shot(s) during a sweep (look: the arc)")
			local shots, off = Round(r, "with the switch", { 0.1, 0.3, 0.5, 0.1, 0.3, 0.2 })
			r:Verdict(shots > 0 and off == shots, ("%d shot(s) during a sweep, Track Quest POIs off in %d (look: no arc)"):format(shots, off))
			r:Sleep(3)
			State(r, "after")
			r:Verdict(QuestTracking() == tracked, "Track Quest POIs back as it was: " .. tostring(QuestTracking()))
			r:Verdict(Parked(), "faded and parked again after the sweeps")
			r:Set("alwaysShowMinimap", true)
			r:Sleep(3)
			r:Shot("the minimap up after the sweeps (areas still drawn?)")
			ns.devSkipDotsTill = nil
		end },
		{ key = "fight", proven = "dotsweep run q5803: switch off and back in a fight, no arc in 3 shots, nothing blocked",
			title = "in a fight: the switch still works and no arc shows", run = function(r)
			if not ns.TestSteps.Cine(r, true) then return end
			DotsOn(r)
			for _, key in ipairs({ "minimapRevealAreas", "minimapRevealTurnIns", "minimapRevealIcons", "minimapRevealMapPin" }) do
				r:Set(key, false)
			end
			ns.devSkipDotsTill = GetTime() + 300
			local tracked = QuestTracking()
			r:Log("Track Quest POIs before: " .. tostring(tracked))
			if not ns.TestSteps.Need(r, "fight", { ask = "Inside a quest's blue area, Find Minerals or Herbs on: hit a mob "
				.. "and keep fighting about 20 s. Keys only, no mouse button held, pointer on open ground" }) then
				return r:Skip("no fight")
			end
			local shots, off, fought = Round(r, "in the fight", { 0.1, 0.3, 0.1 })
			r:Verdict(fought > 0, fought .. " shot(s) during a sweep in the fight")
			r:Verdict(fought > 0 and off == shots,
				("%d shot(s), Track Quest POIs off in %d (look: no arc)"):format(shots, off))
			State(r, "after the fight shots")
			r:Verdict(QuestTracking() == tracked, ("Track Quest POIs back: %s (in a fight %s)"):format(
				tostring(QuestTracking()), tostring(InCombatLockdown() and true or false)))
			ns.devSkipDotsTill = nil
		end },
	},
})
