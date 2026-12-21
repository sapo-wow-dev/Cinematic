-- /cine debug trackowed: a search cut off with the game keeping Track Quest POIs off (made by hand: the
-- box off and the character's note set), then a /reload: the box is back on and the note gone (fix card
-- Tools/audits/2026-12-21-quest-track-owed.md). One Reload click. It leaves the box ON.
-- Into CinematicDB.trackOwedTestLog. Dev copy only.
local _, ns = ...

-- The Tracking menu's Track Quest POIs: its place, and whether it's ticked.
local function Entry()
	local want = Enum.MinimapTrackingFilter and Enum.MinimapTrackingFilter.QuestPOIs
	for i = 1, C_Minimap.GetNumTrackingTypes() do
		local ok, filter = pcall(C_Minimap.GetTrackingFilter, i)
		if ok and type(filter) == "table" and filter.filterID == want then
			local okInfo, info = pcall(C_Minimap.GetTrackingInfo, i)
			return i, okInfo and type(info) == "table" and info.active == true
		end
	end
end

local function State(r, label)
	local _, on = Entry()
	r:Log(("%s: Track Quest POIs %s, note %s"):format(label, tostring(on), tostring(ns.chardb.trackQuestOwed)))
	return on
end

ns.TestKit.Define({
	name = "trackowed",
	key = "trackOwedTest",
	title = "Quest tracking given back after a cut-off search",
	about = "Track Quest POIs off and owed, a reload: it comes back on. One Reload click; it stays on",
	files = { "UI/NodeSweep.lua" },
	steps = {
		{ key = "cut", title = "the box off and owed, then reload", run = function(r)
			local index = Entry()
			if not index then return r:Skip("no Track Quest POIs entry on this character") end
			State(r, "as found")
			C_Minimap.SetTracking(index, false)
			ns.chardb.trackQuestOwed = true
			r:Sleep(1)
			r:Verdict(State(r, "cut") == false, "the box is off, as a cut-off search leaves it")
			r:WaitFor("Click Reload", { check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "back", title = "after the reload: on again", run = function(r)
			r:Sleep(6)
			r:Verdict(State(r, "after the reload") == true, "Track Quest POIs is back on")
			r:Verdict(ns.chardb.trackQuestOwed == nil, "nothing owed any more")
			r:Shot("the minimap with quest tracking back on")
		end },
	},
})
