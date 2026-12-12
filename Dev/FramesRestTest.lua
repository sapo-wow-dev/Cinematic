-- /cine debug framesrest: the frames' pass rests with every HUD row Always,
-- wakes as a frame the game shows only now and then comes up, and rests again
-- as it goes (Frames.lua ns.FramesPassWanted, NOW_AND_THEN; fix card
-- Tools/audits/2026-12-12-frames-rest-now-and-then.md; offline twin
-- Tools/offline/inertframesmatrix.lua). Hands off, about 20 s (it
-- turns CineMode on itself, and back off after).
--   1 rest   every row Always, its settings for the run only: the pass
--            rests (PASS/FAIL); awake: what could fade is logged
--   2 show   the damaged gear figure shown by the test, its row's Always and
--            rule off so CineMode fades it: the pass wakes, the figure's alpha
--            each drawn frame (a flash: any drawn frame over 0.05) (PASS/FAIL)
--   3 hide   hidden again: the pass rests again (PASS/FAIL)
-- The figure stands in for all four (possess bar, quest timer, queue eye):
-- they share the hook. The game runs its own layout as it shows, so this is
-- out of fights only. Into CinematicDB.framesRestTestLog. Dev copy only.
local _, ns = ...

local FIGURE = "DurabilityFrame"
local SETTINGS = { "cineShow", "frameRules", "swingSmartShow", "swingHideOffHand", "handleFrames", "handleAddonFrames",
	"alwaysShowMinimap", "alwaysShowWaypoint" }

local function Plain(value)
	if issecretvalue and issecretvalue(value) then return nil end
	return value
end

-- (Resting, waited for: the pace's slowest look is a second.)
local function WaitRest(r, want, seconds)
	local till = GetTime() + seconds
	r:WaitFor(want and "Waiting for the frames to rest" or "Waiting for the frames to wake", { handsOff = true,
		check = function() return (ns.framesResting == want) or GetTime() >= till end })
	return ns.framesResting == want
end

ns.TestKit.Define({
	name = "framesrest",
	key = "framesRestTest",
	title = "Frames rest with every row Always",
	about = "the frames' pass rests with every row Always, wakes for the damaged gear figure with no flash, rests again",
	settings = SETTINGS,
	files = { "Frames.lua" },
	cineMode = true,
	gamepad = false,
	putBack = function(extra)
		local frame = _G[FIGURE]
		if frame and not InCombatLockdown() then frame:SetShown(extra.shown == true) end
		if extra.cineTurnedOn == true and ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
		return "the figure " .. (extra.shown == true and "shown" or "hidden") .. " again"
	end,
	steps = {
		{ key = "rest", title = "every row Always: the pass rests", handsOff = true, run = function(r)
			if InCombatLockdown() then return r:Abort("in a fight: out of one first") end
			local figure = _G[FIGURE]
			if not figure then return r:Abort("no " .. FIGURE) end
			if not ns.IsCineModeOn() then
				r:Keep("cineTurnedOn", true)
				_G.Cinematic_ToggleCineMode()
			end
			local till = GetTime() + 20
			r:WaitFor("Waiting for CineMode", { handsOff = true,
				check = function() return ns.lastCinematic or GetTime() >= till end })
			if not ns.lastCinematic then return r:Abort("CineMode not on: " .. tostring(ns.cineOffWhy)) end
			r:Keep("shown", Plain(figure:IsShown()) == true)
			figure:Hide()
			local show = {}
			for _, item in ipairs(ns.COMBAT_SHOW) do
				show[item.key], show[ns.FollowKey(item.key)] = true, true
			end
			-- (The figure: no Always, no rule, so CineMode fades it.)
			show.durability = false
			r:Set("handleFrames", true)
			r:Set("handleAddonFrames", false)
			r:Set("swingSmartShow", false)
			r:Set("swingHideOffHand", false)
			r:Set("alwaysShowMinimap", true)
			r:Set("alwaysShowWaypoint", true)
			r:Set("frameRules", { durability = "" })
			r:Set("cineShow", show)
			-- (A rule's answer is kept 0.5 s (Frames.lua SHOWN_KEEP), then in the
			-- list of shown rows till a setting changes: one more change after.)
			r:Sleep(0.7)
			ns.BumpSettings()
			local rested = WaitRest(r, true, 6)
			for _, name in ipairs({ "PossessActionBar", "QuestTimerFrame", "QueueStatusButton", FIGURE }) do
				local frame = _G[name]
				r:Log(("%s: %s"):format(name, frame and ("visible " .. tostring(Plain(frame:IsVisible()))) or "none here"))
			end
			r:Verdict(rested, ("the pass rests (fades %s, managed %d)"):format(tostring(ns.AnyRowFades()), #ns.managed))
			if rested then return end
			for _, item in ipairs(ns.COMBAT_SHOW) do
				if not ns.AlwaysTickOn(item.key) then r:Log("row not Always: " .. item.key) end
			end
			r:Log(("else: force %s, layout fade %s, preview %s, demo %s, settled %s, dead %s, unit part %s"):format(
				tostring(ns.frameForceOn), tostring(ns.layoutFadeUntil), tostring(ns.previewRows), tostring(ns.fadeDemo),
				tostring(ns.framesSettled), tostring(ns.scene and ns.scene.dead), tostring(ns.AnyUnitPartHidden())))
			local names = {}
			for _, entry in ipairs(ns.managed) do names[#names + 1] = tostring(entry.name) .. "/" .. tostring(entry.group) end
			r:Log("managed: " .. table.concat(names, ", "))
		end },
		{ key = "show", title = "the figure shown: the pass wakes, no flash", handsOff = true, run = function(r)
			if not ns.framesResting then return r:Skip("not resting: step 1 says why") end
			local figure, alphas = _G[FIGURE], {}
			-- (Read as each frame's OnUpdates run, the last before it's drawn
			-- unless the tick comes after: the first two are told apart below.)
			local reader = CreateFrame("Frame")
			reader:SetScript("OnUpdate", function()
				if #alphas < 120 then alphas[#alphas + 1] = Plain(figure:GetAlpha()) or -1 end
			end)
			figure:Show()
			local woke = WaitRest(r, false, 3)
			r:Sleep(1.5)
			reader:SetScript("OnUpdate", nil)
			local first, over = {}, 0
			for i, alpha in ipairs(alphas) do
				if i <= 12 then first[i] = ("%.2f"):format(alpha) end
				if alpha > 0.05 then over = over + 1 end
			end
			r:Log(("alpha a frame, from the Show: %s (%d read, %d over 0.05, %.0f fps)"):format(table.concat(first, " "),
				#alphas, over, GetFramerate()))
			r:Verdict(woke, "the pass woke as the figure showed")
			r:Verdict(#alphas > 0 and over <= 1 and alphas[#alphas] <= 0.05,
				("faded at once, not from full: %d frames over 0.05 (1 at most: the tick after the reader)"):format(over))
		end },
		{ key = "hide", title = "the figure hidden: the pass rests again", handsOff = true, run = function(r)
			if ns.framesResting then return r:Skip("never woke: step 2") end
			if Plain(_G[FIGURE]:IsShown()) ~= true then return r:Skip("the figure isn't up") end
			_G[FIGURE]:Hide()
			r:Verdict(WaitRest(r, true, 4), "the pass rests again")
		end },
	},
})
