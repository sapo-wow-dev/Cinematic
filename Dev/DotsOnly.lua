-- The dots-only trial (the user, 2026-12-21, after run q1f2c): while CineMode
-- has the minimap faded, it stays in its place at full size with the game's
-- dots drawn, the map itself invisible. /cine debug dotsonly [on|off], kept
-- over reloads (CinematicDB.devDotsOnly). Ledger: Tools/tests/second-map.md.
-- While on:
--   - the minimap isn't shrunk or parked (ns.minimapStayFullSize), its icons
--     aren't hidden, and no quest blob setter or mask is written (B75);
--   - quest areas go by the Tracking menu's Track Quest POIs, off while faded
--     and back as it comes up (rule forever.minimap.settracking-in-fights);
--   - Nearby Dots' cursor sweep stays off: it moves the minimap, and the dots
--     with it.
-- /cine debug dotsonlytest runs the check. Dev copy, WoW Forever only.
local _, ns = ...

if ns.isRetail or not (ns.SetMinimapIconsHidden and ns.SetMinimapBlobsHidden) then return end

local on = false
local questOff = false -- we turned Track Quest POIs off and owe it back

local function QuestEntry()
	local want = Enum and Enum.MinimapTrackingFilter and Enum.MinimapTrackingFilter.QuestPOIs
	if not (want and C_Minimap and C_Minimap.GetTrackingFilter) then return nil end
	for i = 1, C_Minimap.GetNumTrackingTypes() do
		local ok, filter = pcall(C_Minimap.GetTrackingFilter, i)
		if ok and type(filter) == "table" and filter.filterID == want then
			local okInfo, info = pcall(C_Minimap.GetTrackingInfo, i)
			return i, okInfo and type(info) == "table" and info.active == true
		end
	end
end

-- Only on a change: the minimap's alpha is set many times over a fade.
local function QuestAreas(hide)
	if hide == questOff then return end
	local index, active = QuestEntry()
	if not index then return end
	if hide then
		if active and pcall(C_Minimap.SetTracking, index, false) then
			questOff = true
			if ns.chardb then ns.chardb.devDotsQuestOwed = true end
		end
	else
		pcall(C_Minimap.SetTracking, index, true)
		questOff = false
		if ns.chardb then ns.chardb.devDotsQuestOwed = nil end
	end
end

local iconsHidden, blobsHidden, canSweep = ns.SetMinimapIconsHidden, ns.SetMinimapBlobsHidden, ns.CanCursorSweepMinimap

ns.SetMinimapIconsHidden = function(hidden)
	return iconsHidden(hidden and not on)
end
ns.SetMinimapBlobsHidden = function(hidden, parked)
	if not on then
		QuestAreas(false)
		return blobsHidden(hidden, parked)
	end
	blobsHidden(false)
	QuestAreas(hidden and true or false)
end
ns.CanCursorSweepMinimap = function()
	return not on and canSweep()
end

-- The minimap's fade applied again, so a change takes at once.
local function Refresh()
	for _, entry in ipairs(ns.managed or {}) do
		if entry.frame == Minimap then ns.SetEntryAlpha(entry, entry.alpha or 1) end
	end
end

function ns.IsDotsOnly() return on end

function ns.SetDotsOnly(want)
	on = want and true or false
	CinematicDB.devDotsOnly = on or nil
	if on then
		if ns.EndCursorSweep then ns.EndCursorSweep("dots only") end
		if ns.CursorSweepLetGo then ns.CursorSweepLetGo() end
		ns.minimapStayFullSize = true
	else
		ns.minimapStayFullSize = nil
		QuestAreas(false)
	end
	Refresh()
end

function ns.DotsOnlyCommand(arg)
	local want = arg == "on" or (arg ~= "off" and not on)
	ns.SetDotsOnly(want)
	ns.Print("dots only: " .. (want and "on" or "off"))
end

local login = CreateFrame("Frame")
login:RegisterEvent("PLAYER_LOGIN")
login:SetScript("OnEvent", function()
	-- (Cut off with Quest POIs off, a reload in the faded map: back first.)
	if ns.chardb and ns.chardb.devDotsQuestOwed then
		questOff = true
		QuestAreas(false)
	end
	if CinematicDB and CinematicDB.devDotsOnly then ns.SetDotsOnly(true) end
end)

local REVEALS = { "minimapRevealTurnIns", "minimapRevealAreas", "minimapRevealMapPin", "minimapRevealIcons",
	"minimapQuestGivers", "minimapQuestie", "minimapRevealOnPing", "minimapIndoors", "minimapKeepQuest" }

local function Faded(r, label)
	local faded = r:WaitStable(function() return (Minimap:GetEffectiveAlpha() or 1) < 0.02 end, 1, 15)
	if not faded then r:Log(("  %s: the minimap didn't fade (alpha %.2f)"):format(label, Minimap:GetEffectiveAlpha() or -1)) end
	return faded
end

local function State(r, label)
	r:Fields(label, {
		alpha = function() return Minimap:GetEffectiveAlpha() end,
		scale = function() return Minimap:GetScale() end,
		left = function() return Minimap:GetLeft() end,
		top = function() return Minimap:GetTop() end,
		icons = function() return ns.MinimapIconState() end,
		questPOIs = function() return select(2, QuestEntry()) end,
		sweep = function() return ns.CanCursorSweepMinimap() end,
	})
end

ns.TestKit.Define({
	name = "dotsonlytest",
	key = "dotsOnlyTest",
	title = "Dots only trial",
	about = "the faded minimap kept in place, its dots shown and the map invisible",
	needs = "Outdoors, standing where your minimap shows a dot (ore or herb best), mouse off the minimap",
	files = { "Dev/DotsOnly.lua" },
	cineMode = true,
	putBack = function(extra)
		if extra.keep then return "dots only left on, as you chose (/cine debug dotsonly to turn it off)" end
		-- ("Turn it off" is off, whatever it was before: run q587a put it back on.)
		ns.SetDotsOnly(extra.was == true and extra.keep == nil)
		return "dots only " .. (on and "on" or "off") .. " again, as before"
	end,
	steps = {
		{ key = "faded", title = "dots only, faded",
			run = function(r)
				r:Keep("was", on)
				for _, key in ipairs(REVEALS) do
					if ns.db[key] then r:Set(key, false) end
				end
				if _G.Cinematic_ToggleCineMode and not ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
				ns.SetDotsOnly(false)
				if not r:Verdict(Faded(r, "trial off"), "CineMode faded the minimap") then return end
				State(r, "trial off")
				r:Shot("1 trial off, CineMode faded (as the game is now)", { behind = Minimap })
				local shrunk = Minimap:GetScale()
				local index, active = QuestEntry()
				ns.SetDotsOnly(true)
				r:Sleep(3)
				State(r, "trial on")
				r:Verdict((Minimap:GetEffectiveAlpha() or 1) < 0.02, "still invisible")
				r:Verdict(Minimap:GetScale() > 0.5, ("full size in its place (scale %.3f, %.3f before)"):format(
					Minimap:GetScale(), shrunk))
				r:Verdict(ns.MinimapIconState():find("icons hidden false", 1, true) ~= nil, "its icons are drawn")
				if index and active then
					r:Verdict(select(2, QuestEntry()) == false, "Track Quest POIs off while faded")
				end
				r:Shot("2 dots only, CineMode faded", { behind = Minimap })
				ns.SetDotsOnly(false)
				r:Sleep(1)
				Faded(r, "trial off again")
				State(r, "trial off again")
				r:Shot("3 trial off again, faded", { behind = Minimap })
				if index and active then
					r:Verdict(select(2, QuestEntry()) == true, "Track Quest POIs back on with the trial off")
				end
			end },
		{ key = "walk", title = "walk about with dots only, pictures as you go",
			run = function(r)
				ns.SetDotsOnly(true)
				r:WaitFor("Click Ready, then walk toward an ore or herb for half a minute (mouse off the minimap).",
					{ buttons = { "Ready" } })
				r:Prompt("Walk now: pictures are being taken.", nil, nil, nil, true)
				Faded(r, "walk")
				for i = 1, 4 do
					r:Sleep(6)
					State(r, "walk " .. i)
					r:Shot(("4 dots only while walking, %d of 4"):format(i), { behind = Minimap })
				end
				-- (The same place with the whole map, to see which dot is what.)
				ns.SetDotsOnly(false)
				if ns.IsCineModeOn() then _G.Cinematic_ToggleCineMode() end
				r:Sleep(2)
				r:Shot("5 the normal minimap, to compare", { behind = Minimap })
				_G.Cinematic_ToggleCineMode()
			end },
		{ key = "keep", title = "keep it on to try?",
			run = function(r)
				ns.SetDotsOnly(true)
				local _, answer = r:WaitFor("Dots only is on. Keep it on to walk around and watch for nodes?",
					{ buttons = { "Keep it on", "Turn it off" } })
				r:Keep("keep", answer == "Keep it on")
				r:Log("  you chose: " .. tostring(answer))
			end },
	},
})
