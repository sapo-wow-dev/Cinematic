-- /cine debug flareuiquesthover: FlareUI's quest tracker with its row on
-- Mouseover (CineMode on), the mouse resting on one of its quest lines: the
-- tracker must stay up. Same question as questiequesthover and euiquesthover.
-- Lead from the code, not yet seen in game: FlareUI lays one secure click
-- button (FlareUI.ObjectiveTracker.secureClick, unnamed, a child of UIParent)
-- over the quest line the mouse enters, so the mouse's frame is no longer
-- inside FlareUI_ObjectiveTracker (Frames.lua ns.IsEntryHovered / FocusChain).
--   1 ready  FlareUI set up by its recipe (Dev/FlareUISupportTest.lua)
--   2 hover  the row set to Mouseover for the run; YOU rest the mouse on a
--            quest line in FlareUI's tracker; 6 s sampled every 0.25 s: the
--            frame under the mouse and its parents, our hover answer for the
--            tracker and its alpha (PASS: it answers yes and stays up for
--            every sample the click button has the mouse)
-- Into CinematicDB.flareUIQuestHoverTestLog. Dev copy only.
local _, ns = ...

local SETTINGS = { "cineShow", "frameRules", "mouseover", "handleFrames", "handleAddonFrames" }
local SAMPLE, SAMPLES = 0.25, 24

local function Plain(value)
	if issecretvalue and issecretvalue(value) then return nil end
	return value
end

local function Name(frame)
	if type(frame) ~= "table" then return tostring(frame) end
	local ok, name = pcall(frame.GetDebugName, frame)
	return ok and tostring(name) or "?"
end

-- The frame and its parents, up to 8, as names.
local function Chain(frame)
	local out = {}
	while frame and #out < 8 do
		out[#out + 1] = Name(frame)
		if frame.IsForbidden and frame:IsForbidden() then break end
		frame = frame:GetParent()
	end
	return table.concat(out, " < ")
end

-- Its click button: FlareUI's namespace is its global, the field is made at the
-- first quest line the mouse enters (nil till then).
local function ClickButton()
	local flare = _G.FlareUI
	local ot = type(flare) == "table" and flare.ObjectiveTracker
	return type(ot) == "table" and ot.secureClick or nil
end

local function TrackerEntry()
	local tracker = _G.FlareUI_ObjectiveTracker
	for _, entry in ipairs(ns.managed) do
		if entry.frame == tracker then return entry, tracker end
	end
	return nil, tracker
end

ns.TestKit.Define({
	name = "flareuiquesthover",
	key = "flareUIQuestHoverTest",
	title = "FlareUI quest tracker stays up under the mouse",
	about = "its row on Mouseover, the mouse on a quest title: the tracker stays up while its click button has the mouse",
	settings = SETTINGS,
	files = { "Frames.lua", "Support/FlareUI.lua" },
	cineMode = true,
	gamepad = false,
	addons = { "FlareUI" },
	needs = "WoW Forever, FlareUI's quest tracker showing at least one quest, out of a fight",
	putBack = function(extra)
		if extra.cineTurnedOn == true and ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
		return "CineMode back as it was"
	end,
	steps = {
		-- (Its own step: the recipe turns the tracker on and asks for a reload, and a
		-- reload at the LAST step ended the run, qf288: no hover step ever ran.)
		{ key = "ready", title = "FlareUI set up, its tracker on", run = function(r)
			if InCombatLockdown() then return r:Abort("in a fight: out of one first") end
			r:AddonReady("FlareUI")
		end },
		{ key = "hover", title = "rest the mouse on a quest line: the tracker stays up", run = function(r)
			if InCombatLockdown() then return r:Abort("in a fight: out of one first") end
			-- (Straight after the login's reload our scan hasn't picked it up yet: q2313.)
			local entry, tracker = TrackerEntry()
			local wait = GetTime() + 15
			r:WaitFor("Waiting for FlareUI's tracker to be picked up", { handsOff = true,
				check = function()
					entry, tracker = TrackerEntry()
					return entry ~= nil or GetTime() >= wait
				end })
			if not tracker then return r:Abort("no FlareUI_ObjectiveTracker: its Objective Tracker is off?") end
			if not entry then
				local names = {}
				for _, e in ipairs(ns.managed) do
					local n = tostring(e.name)
					if n:find("FlareUI") or e.group == "quests" then names[#names + 1] = n .. "/" .. tostring(e.group) end
				end
				r:Log(("tracker shown %s; managed with FlareUI/quests: %s"):format(tostring(Plain(tracker:IsShown())), table.concat(names, ", ")))
				return r:Abort("the tracker isn't a managed frame of ours")
			end
			if not ns.IsCineModeOn() then
				r:Keep("cineTurnedOn", true)
				_G.Cinematic_ToggleCineMode()
			end
			local show = {}
			for _, item in ipairs(ns.COMBAT_SHOW) do
				show[item.key], show[ns.FollowKey(item.key)] = true, true
			end
			-- (The quest tracker's row: no Always, no rule: only the mouse brings it up.)
			show.quests = false
			r:Set("handleFrames", true)
			r:Set("handleAddonFrames", true)
			r:Set("mouseover", true)
			r:Set("frameRules", { quests = "" })
			r:Set("cineShow", show)
			r:Sleep(0.7)
			ns.BumpSettings()
			r:Log(("row %s group %s frame %s, shown %s"):format(tostring(entry.row), tostring(entry.group),
				Name(tracker), tostring(Plain(tracker:IsShown()))))
			-- Waits for the mouse to be on a quest title (its overlay is up then).
			local till = GetTime() + 90
			local overlay, lastSaid = nil, GetTime()
			r:WaitFor("Rest the mouse on a quest line in FlareUI's tracker, and keep it there", {
				seconds = 90,
				check = function()
					local focus = ns.MouseFocus()
					if focus and focus == ClickButton() then overlay = focus end
					-- (q2269 timed out after 90 s: what the mouse was on then.)
					if not overlay and GetTime() - lastSaid >= 10 then
						lastSaid = GetTime()
						r:Log("waiting, the mouse is on: " .. Chain(focus))
					end
					return overlay ~= nil or GetTime() >= till
				end })
			if not overlay then return r:Abort("the mouse never got on a quest title (FlareUI's click button never had it: only quest lines get one, not in a fight or with another quest log addon)") end
			local over, down, cardUp = 0, 0, 0
			for i = 1, SAMPLES do
				local focus = ns.MouseFocus()
				local hovered = ns.FrameEntryHovered(entry, focus) and true or false
				local alpha = Plain(tracker:GetEffectiveAlpha()) or -1
				local card = false
				for _, kid in ipairs({ UIParent:GetChildren() }) do
					if ns.Reachable(kid) and Plain(kid:GetFrameStrata()) == "TOOLTIP" and kid ~= GameTooltip
						and Plain(kid:IsShown()) and not kid:GetName() and kid:GetNumRegions() > 3 then
						card = true
						break
					end
				end
				r:Log(("t %.2f focus %s | overlay up %s, a card up %s | hovered %s, tracker alpha %.2f"):format(
					i * SAMPLE, Chain(focus), tostring(Plain(overlay:IsShown())), tostring(card), tostring(hovered), alpha))
				if focus == overlay then
					over = over + 1
					-- (The fade in takes about a second: run qeb8c came up 0.40 to 1.00 in 1 s.)
					if not hovered or (i * SAMPLE > 1.5 and alpha < 0.95) then down = down + 1 end
					if card then cardUp = cardUp + 1 end
				end
				r:Sleep(SAMPLE)
			end
			r:Verdict(over > 0, ("the overlay had the mouse for %d of %d samples"):format(over, SAMPLES))
			r:Verdict(down == 0, ("with the overlay under the mouse, %d samples said not hovered or the tracker dim"):format(down))
		end },
	},
})
