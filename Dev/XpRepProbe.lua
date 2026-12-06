-- /cine debug xprepprobe: before splitting the Experience and reputation bars
-- row into an XP row and a Rep row, and showing a bar for a moment each time
-- it crosses 5% (2026-12-06 plan). What the probe settles:
--   * which game bar sits in which container (MainStatusTrackingBarContainer,
--     SecondaryStatusTrackingBarContainer: the game puts bars in them by
--     priority, so a container isn't always XP or always rep), and the field
--     that says so (container.shownBarIndex, container.bars);
--   * the numbers a 5% step would read: UnitXP / UnitXPMax, the watched
--     faction (C_Reputation.GetWatchedFactionData or GetWatchedFactionInfo),
--     and each shown bar's own StatusBar (min, max, value): secret or plain;
--   * optional: on one XP or rep gain, whether those numbers are new at the
--     event itself or only a frame later (our handler may run before the
--     game's own bar updates).
-- Into CinematicDB.xpRepProbeLog. Dev copy only.
local _, ns = ...

local Shown = ns.TestKit.Shown
local CONTAINERS = { "MainStatusTrackingBarContainer", "SecondaryStatusTrackingBarContainer" }

local function Secret(value) return (issecretvalue and issecretvalue(value)) and true or false end

-- The enum's name for a bar index.
local function BarName(index)
	local info = _G.StatusTrackingBarInfo
	if not (info and info.BarsEnum) then return tostring(index) end
	for name, value in pairs(info.BarsEnum) do
		if value == index then return name end
	end
	return tostring(index)
end

local function Call(fn, ...)
	if type(fn) ~= "function" then return "no such call" end
	local results = { pcall(fn, ...) }
	if not results[1] then return "error: " .. tostring(results[2]) end
	local parts = {}
	for i = 2, #results do parts[#parts + 1] = Shown(results[i]) end
	return #parts == 0 and "(nothing)" or table.concat(parts, ", ")
end

local function StatusBarLine(bar)
	local sb = bar and bar.StatusBar
	if not (sb and sb.GetMinMaxValues) then return "no StatusBar" end
	local lo, hi = sb:GetMinMaxValues()
	local value = sb:GetValue()
	return ("min %s max %s value %s (secret %s/%s/%s), shown %s"):format(Shown(lo), Shown(hi), Shown(value),
		tostring(Secret(lo)), tostring(Secret(hi)), tostring(Secret(value)), tostring(bar:IsShown()))
end

local function Containers(r, label)
	local info = _G.StatusTrackingBarInfo
	if info and info.BarPriorities then
		local parts = {}
		for index, priority in pairs(info.BarPriorities) do parts[#parts + 1] = BarName(index) .. "=" .. priority end
		table.sort(parts)
		r:Log(label .. ": BarPriorities " .. table.concat(parts, ", "))
	else
		r:Log(label .. ": no StatusTrackingBarInfo.BarPriorities")
	end
	local manager = _G.StatusTrackingBarManager
	r:Log(("%s: manager %s, shown %s, alpha %s, faded by Cinematic %s"):format(label, tostring(manager ~= nil),
		Shown(manager and manager:IsShown()), Shown(manager and manager:GetAlpha()),
		Shown(manager and ns.IsFaded and ns.IsFaded(manager))))
	for _, name in ipairs(CONTAINERS) do
		local c = _G[name]
		if not c then
			r:Log(("%s: %s missing"):format(label, name))
		else
			r:Log(("%s: %s shown %s visible %s alpha %s, shownBarIndex %s (%s), pending %s, faded by Cinematic %s,"
				.. " fading anims in/out %s/%s"):format(label, name, Shown(c:IsShown()), Shown(c:IsVisible()),
				Shown(c:GetAlpha()), Shown(c.shownBarIndex), BarName(c.shownBarIndex), Shown(c.pendingBarToShowIndex),
				Shown(ns.IsFaded and ns.IsFaded(c)), Shown(c.FadeInAnimation and c.FadeInAnimation:IsPlaying()),
				Shown(c.FadeOutAnimation and c.FadeOutAnimation:IsPlaying())))
			if type(c.bars) == "table" then
				for index, bar in pairs(c.bars) do
					r:Log(("%s:   %s bar %s: %s"):format(label, name, BarName(index), StatusBarLine(bar)))
				end
			else
				r:Log(("%s:   %s has no .bars"):format(label, name))
			end
		end
	end
end

local function Numbers(r, label)
	local xp, top = UnitXP("player"), UnitXPMax("player")
	r:Log(("%s: UnitXP %s / UnitXPMax %s (secret %s/%s), level %s of %s, IsXPUserDisabled %s,"
		.. " CanShowExperienceBar %s, rested %s"):format(label, Shown(xp), Shown(top), tostring(Secret(xp)),
		tostring(Secret(top)), Shown(UnitLevel("player")), Call(GetMaxPlayerLevel), Call(IsXPUserDisabled),
		Call(_G.GameRulesUtil and _G.GameRulesUtil.CanShowExperienceBar), Call(_G.GetXPExhaustion)))
	local data = C_Reputation and C_Reputation.GetWatchedFactionData and C_Reputation.GetWatchedFactionData()
	if type(data) == "table" then
		local parts = {}
		for key, value in pairs(data) do parts[#parts + 1] = key .. "=" .. Shown(value) end
		table.sort(parts)
		r:Log(label .. ": GetWatchedFactionData " .. table.concat(parts, ", "))
		local id = data.factionID
		r:Log(("%s: faction %s IsMajorFaction %s, IsFactionParagon %s, friendship %s"):format(label, Shown(id),
			Call(C_Reputation.IsMajorFaction, id), Call(C_Reputation.IsFactionParagon, id),
			Call(C_GossipInfo and C_GossipInfo.GetFriendshipReputation, id)))
	else
		r:Log(label .. ": GetWatchedFactionData " .. Shown(data) .. " (none watched, or no such call)")
	end
	r:Log(label .. ": GetWatchedFactionInfo " .. Call(_G.GetWatchedFactionInfo))
end


ns.TestKit.Define({
	name = "xprepprobe",
	key = "xpRepProbe",
	title = "XP and rep bars: containers and numbers",
	about = "which bar the game puts in each container, and the XP / rep numbers a 5% step would read",
	needs = "Any character; a watched reputation helps (Reputation window: Show as Experience Bar)",
	gamepad = false,
	files = { "Frames.lua", "Dev/XpRepProbe.lua" },
	steps = {
		{ key = "now", title = "containers and numbers now", seconds = 2, run = function(r)
			if not _G.StatusTrackingBarManager then
				return r:Skip("no StatusTrackingBarManager on this client")
			end
			Containers(r, "now")
			Numbers(r, "now")
			r:Shot("the bars now")
			local c = _G.MainStatusTrackingBarContainer
			r:Verdict(c and c.shownBarIndex ~= nil and type(c.bars) == "table",
				"containers say which bar they show (shownBarIndex, bars)")
		end },
		-- (q09ac, Forever: no faction watched, so rep's numbers and which
		-- container it takes were left open; and the manager read alpha 0
		-- (faded by Cinematic) while CineMode was off and the XP bar was up.)
		{ key = "rep", title = "a watched faction: where it sits", seconds = 6, run = function(r)
			local api = C_Reputation
			if not (api and api.SetWatchedFactionByIndex and api.GetNumFactions and api.GetFactionDataByIndex) then
				return r:Skip("no C_Reputation watch calls on this client")
			end
			local before = api.GetWatchedFactionData and api.GetWatchedFactionData()
			local picked
			if type(before) == "table" and before.factionID then
				r:Log("a faction is watched already: " .. Shown(before.name))
			else
				for index = 1, api.GetNumFactions() do
					local data = api.GetFactionDataByIndex(index)
					if type(data) == "table" and not data.isHeader and data.name and data.name ~= "" then
						picked = index
						r:Log(("watching faction %d (%s) for the test"):format(index, Shown(data.name)))
						break
					end
				end
				if not picked then return r:Skip("no faction to watch") end
				local ok, err = pcall(api.SetWatchedFactionByIndex, picked)
				r:Log("SetWatchedFactionByIndex: " .. (ok and "ok" or tostring(err)))
			end
			-- (The game's containers fade out and in, 0.5 s each, as bars change places.)
			r:Sleep(1.5)
			Numbers(r, "rep watched")
			Containers(r, "rep watched")
			r:Shot("XP and rep bars both")
			local main = _G.MainStatusTrackingBarContainer
			local second = _G.SecondaryStatusTrackingBarContainer
			r:Log(("rep watched: main shows %s, secondary shows %s"):format(BarName(main and main.shownBarIndex),
				BarName(second and second.shownBarIndex)))
			-- (Read before the watch is put back: q7525 read it after and failed.)
			local repIn = main and second and (main.shownBarIndex == 1 or second.shownBarIndex == 1)
			if picked then
				pcall(api.SetWatchedFactionByIndex, 0)
				r:Sleep(1.5)
				Containers(r, "watch put back")
			end
			r:Verdict(repIn, "the watched faction's bar is in a container")
		end },
		{ key = "gain", title = "one XP or rep gain (optional)", run = function(r)
			-- (UPDATE_FACTION also comes with no gain: kept only when a number moved.)
			local giveUp = GetTime() + 90
			local xpBefore = UnitXP("player")
			local got = r:WaitFor("Optional: kill one enemy or turn in a quest that gives XP or rep."
				.. " Skips by itself in 90 s.", { events = { "PLAYER_XP_UPDATE", "UPDATE_FACTION" }, seconds = 90,
				check = function() return GetTime() >= giveUp and "timeout" end })
			if got == "timeout" then return r:Skip("no gain in 90 s (fine: step 1 holds the main answers)") end
			r:Log(("woke on %s (XP before %s)"):format(tostring(got), Shown(xpBefore)))
			-- (At the event itself (the kit resumes inside it), then a frame later:
			-- does the game's own bar lag the API numbers?)
			Numbers(r, "at the gain")
			Containers(r, "at the gain")
			r:Sleep(0.1)
			Numbers(r, "a frame later")
			Containers(r, "a frame later")
			r:Shot("the bars after the gain")
			r:Pass("gain logged")
		end },
	},
})
