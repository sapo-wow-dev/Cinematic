-- /cine debug clickthrough (dev copy only): a frame CineMode hides, or is
-- fading in, takes no clicks (2026-12-17, the user: the quest tracker with its
-- Mouseover group off still took clicks in CineMode). Offline twin:
-- Tools/offline/clickthrough.lua. Nothing to do: it runs and says DONE.
--   1 hidden    CineMode on, every faded frame (every group but the left-out
--               ones) has none of its kept frames taking clicks
--   2 fading in CineMode off: a frame fading up takes none until it arrives
--               at full, then takes them as usual (read every frame)
--   3 motion    CineMode on: every frame turned click-off still notices the mouse
--               (motion on), the hover the groups' reveal reads
--   4 hover     the mouse on a buff icon (one ask): the buffs come up, as the
--               hover check counts a click-off icon (2026-12-17, the user: "mousing
--               over frames is not working as good": IsMouseEnabled read false)
-- Into CinematicDB.clickThroughTestLog.
local _, ns = ...
local Steps = ns.TestSteps

-- (What Frames.lua leaves alone: no clicks of their own, the minimap, raid tiles.)
local SKIP = {
	prd = true, prdpower = true, prdmana = true, waypoint = true, gamepadreticle = true,
	minimap = true, minimapheader = true, raidplayers = true, raidpets = true,
}

-- The frames of an entry that take clicks now, from the kept list (the walk
-- Frames.lua made when it turned them off). nil: nothing kept yet.
local function Taking(entry)
	local list = entry.clicksKnown
	if not list then return nil end
	local n = 0
	for i = 1, #list do
		local frame = list[i]
		if ns.Reachable(frame) and ns.Flag(frame:IsMouseClickEnabled()) then n = n + 1 end
	end
	return n
end

local function Candidates()
	local out = {}
	for _, entry in ipairs(ns.managed) do
		local frame = entry.frame
		if frame and frame.SetMouseClickEnabled and frame.GetChildren and not SKIP[entry.group] and not entry.manaSecret
			and not entry.standInSecret and not entry.hiddenFloor then
			out[#out + 1] = entry
		end
	end
	return out
end

ns.TestKit.Define({
	name = "clickthrough",
	key = "clickThroughTest",
	title = "Hidden frames let clicks through",
	about = "CineMode hides the UI: nothing hidden or fading in takes clicks, then it does once it's back; nothing to do",
	needs = "out of a fight",
	gamepad = false,
	cineMode = true, -- (the test turns CineMode on itself, and puts it back)
	settings = {},
	files = { "Frames.lua" },
	putBack = function() return "nothing of its own" end,
	context = function()
		return ("CineMode %s, %d managed frames"):format(tostring(ns.IsCineModeOn and ns.IsCineModeOn()), #ns.managed)
	end,
	steps = {
		{ key = "hidden", title = "every hidden frame takes no clicks", handsOff = true, run = function(r)
			Steps.Need(r, "outOfFight", { ask = "Leave the fight first", handsOff = true })
			if not Steps.Cine(r, true, { keep = "cineWas" }) then return end
			-- (Each frames pass walks two frames at most: wait till every hidden one
			-- has been, up to 12 s. qa5e7 read after 1.5 s: 3 of 58 walked, the quest
			-- tracker not yet, and passed on that.)
			local till, waiting = GetTime() + 12
			repeat
				waiting = 0
				for _, entry in ipairs(Candidates()) do
					if entry.alpha == 0 and ns.Flag(entry.frame:IsShown()) and entry.clicksKnown == nil
						and not entry.clicksOff then
						waiting = waiting + 1
					end
				end
				if waiting > 0 then r:Sleep(0.25) end
			until waiting == 0 or GetTime() > till
			r:Log(("walked, %d hidden frame(s) still not walked after the wait"):format(waiting))
			-- (qa540: 40 of 58 never walked, and the check let it through. Named, to find why.)
			local unwalked = {}
			for _, entry in ipairs(Candidates()) do
				if entry.alpha == 0 and ns.Flag(entry.frame:IsShown()) and entry.clicksKnown == nil and not entry.clicksOff then
					unwalked[#unwalked + 1] = ("%s (%s) target %s shrink %s ownAlpha %s kids %s"):format(tostring(entry.name),
						tostring(entry.group), tostring(entry.dirtyTarget), tostring(entry.shrinkWhenFaded),
						tostring(entry.ownAlpha), tostring(entry.frame.GetNumChildren and entry.frame:GetNumChildren()))
				end
			end
			for i = 1, math.min(#unwalked, 45) do r:Log("  not walked: " .. unwalked[i]) end
			local bad, hidden, checked = {}, 0, 0
			for _, entry in ipairs(Candidates()) do
				if entry.alpha == 0 and ns.Flag(entry.frame:IsShown()) then
					hidden = hidden + 1
					local taking = Taking(entry)
					if taking ~= nil then
						checked = checked + 1
						if taking > 0 then bad[#bad + 1] = ("%s (%s) %d"):format(tostring(entry.name), tostring(entry.group), taking) end
					end
				end
			end
			r:Log(("%d hidden frames, %d with kept frames checked"):format(hidden, checked))
			-- (q7b19: a frame with no GetChildren was walked: "attempt to call a nil value". Named here.)
			r:Log("a frame with no GetChildren met in the walk: " .. tostring(ns.clicksNoChildrenSeen or "none"))
			r:Verdict(waiting == 0 and checked > 0,
				("every hidden frame was walked and checked (%d of %d, %d never walked)"):format(checked, hidden, waiting))
			r:Verdict(#bad == 0, #bad == 0 and "no hidden frame still has a frame taking clicks"
				or ("still taking clicks: " .. table.concat(bad, "; ")))
			for _, entry in ipairs(Candidates()) do
				if entry.group == "quests" and entry.alpha == 0 then
					r:Log(("quest tracker hidden: %s frames still taking clicks (hover group on or off, as yours)"):format(tostring(Taking(entry))))
				end
			end
		end },
		{ key = "fadingin", title = "fading up takes none until it arrives", handsOff = true, run = function(r)
			Steps.Need(r, "outOfFight", { ask = "Leave the fight first", handsOff = true })
			if not Steps.Cine(r, true) then return end
			r:Sleep(1.5)
			local pick
			for _, entry in ipairs(Candidates()) do
				if entry.alpha == 0 and entry.group == "quests" and Taking(entry) ~= nil then pick = entry break end
			end
			if not pick then
				for _, entry in ipairs(Candidates()) do
					if entry.alpha == 0 and Taking(entry) ~= nil then pick = entry break end
				end
			end
			if not pick then r:Skip("no hidden frame with clickable parts to watch") return end
			r:Log(("watching %s (%s)"):format(tostring(pick.name), tostring(pick.group)))
			-- (CineMode off: it all fades up. Read every frame till it arrives.)
			Cinematic_ToggleCineMode()
			r.cineAllowed = false
			local early, steps, arrived = 0, 0, false
			local till = GetTime() + 6
			while GetTime() < till do
				local alpha, target = pick.alpha or 0, pick.dirtyTarget or 1
				local taking = Taking(pick) or 0
				if alpha > 0 and alpha < target - 0.001 then
					steps = steps + 1
					if taking > 0 then early = early + 1 end
				elseif alpha >= target - 0.001 and target > 0 then
					arrived = true
					break
				end
				r:Sleep(0.016)
			end
			r:Sleep(0.3)
			r:Log(("fade read at %d frames while below its target; %d with clicks on; arrived %s"):format(
				steps, early, tostring(arrived)))
			r:Verdict(arrived, "the frame came up all the way")
			r:Verdict(steps > 0, "at least one frame of the fade was read")
			r:Verdict(early == 0, ("no clicks while fading up (%d of %d frames had them)"):format(early, steps))
			local after = Taking(pick)
			local all = pick.clicksKnown and #pick.clicksKnown or 0
			r:Verdict(after == nil or after == all or pick.clicksOff == nil,
				("arrived: its clicks back (%s taking of %d kept)"):format(tostring(after), all))
		end },
		{ key = "motion", title = "click-off frames still notice the mouse", handsOff = true, run = function(r)
			Steps.Need(r, "outOfFight", { ask = "Leave the fight first", handsOff = true })
			if not Steps.Cine(r, true) then return end
			r:Sleep(4)
			local kept, lost, noMotionApi, clickOffEnabled = 0, {}, 0, 0
			for _, entry in ipairs(Candidates()) do
				local list = entry.clicksOff and entry.clicksKnown
				if list then
					for i = 1, #list do
						local frame = list[i]
						if ns.Reachable(frame) then
							if not frame.IsMouseMotionEnabled then
								noMotionApi = noMotionApi + 1
							else
								kept = kept + 1
								if ns.Flag(frame:IsMouseEnabled()) then clickOffEnabled = clickOffEnabled + 1 end
								if not ns.Flag(frame:IsMouseMotionEnabled()) and #lost < 20 then
									lost[#lost + 1] = ("%s (%s) %s"):format(tostring(entry.name), tostring(entry.group), tostring(frame:GetDebugName()))
								end
							end
						end
					end
				end
			end
			r:Log(("%d click-off frames read, %d without the motion call, %d still answer IsMouseEnabled true"):format(
				kept, noMotionApi, clickOffEnabled))
			r:Verdict(kept > 0, "some click-off frames were read")
			r:Verdict(#lost == 0, #lost == 0 and "every click-off frame still has mouse motion on"
				or ("lost motion: " .. table.concat(lost, "; ")))
		end },
		{ key = "hover", title = "the mouse on a buff icon", run = function(r)
			Steps.Need(r, "outOfFight", { ask = "Leave the fight first", handsOff = true })
			if not Steps.Cine(r, true) then return end
			r:Sleep(4)
			local pick
			for _, entry in ipairs(Candidates()) do
				if entry.group == "buffs" and entry.alpha == 0 and entry.clicksOff and entry.clicksKnown and #entry.clicksKnown > 0 then
					pick = entry
					break
				end
			end
			if not pick then r:Skip("no hidden buffs frame with click-off icons (no buffs on you?)") return end
			local function OnIcon()
				for _, frame in ipairs(pick.clicksKnown) do
					if ns.Reachable(frame) and ns.Flag(frame:IsVisible()) and ns.Flag(frame:IsMouseOver()) then return true end
				end
				return false
			end
			r:WaitFor("Put the mouse where one of your BUFF icons is (they are faded) and leave it there till DONE",
				{ check = OnIcon })
			-- (B93, 2026-12-18: the icons must take clicks while the buffs fade up under the
			-- mouse, not only once they have arrived. Read every frame of the fade.)
			local fadeSteps, fadeOn = 0, 0
			local till = GetTime() + 2
			while GetTime() < till do
				local alpha, target = pick.alpha or 0, pick.dirtyTarget or 1
				if alpha >= target - 0.001 and target > 0 then break end
				if alpha > 0 then
					fadeSteps = fadeSteps + 1
					if (Taking(pick) or 0) > 0 then fadeOn = fadeOn + 1 end
				end
				r:Sleep(0.016)
			end
			r:Log(("fade under the mouse: %d frames read below the target, %d with the icons taking clicks"):format(fadeSteps, fadeOn))
			if fadeSteps > 0 then
				r:Verdict(fadeOn == fadeSteps, ("the buff icons take clicks all through the fade up under the mouse (%d of %d)"):format(fadeOn, fadeSteps))
			else
				r:Log("the fade was over before it was read: clicks during it not judged")
			end
			r:Prompt("Hands off: keep the mouse there", nil, nil, nil, true)
			r:Sleep(1.5)
			if not OnIcon() then return r:Fail("the mouse left the icon: nothing read") end
			r:Log(("buffs %s: alpha %s, clicksOff %s, hovered %s"):format(tostring(pick.name), tostring(pick.alpha),
				tostring(pick.clicksOff), tostring(ns.IsEntryHovered(pick))))
			r:Verdict(ns.IsEntryHovered(pick) == true, "the hover check counts the click-off icon under the mouse")
			r:Verdict((pick.alpha or 0) > 0, "the buffs came up under the mouse")
			r:Shot("buffs, hovered")
		end },
	},
})
