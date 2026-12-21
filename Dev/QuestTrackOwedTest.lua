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

-- The box's tick clicked: the question accepted, then what the game has.
local function Tick(r, label)
	local box = ns.questPOIFrame
	box.check:Click()
	r:Sleep(0.6)
	local popup = ns.PopupVisible("CINEMATIC_GAME_SETTING")
	if not r:Require(popup ~= nil, label .. ": it asks first") then return end
	r:Shot(label .. ": the question")
	StaticPopupDialogs.CINEMATIC_GAME_SETTING.OnAccept(popup, popup.data)
	ns.HidePopup("CINEMATIC_GAME_SETTING")
	r:Sleep(1)
	local on = State(r, label)
	r:Verdict((box.check:GetChecked() and true or false) == on, label .. ": the tick shows what the game has")
	return on
end

ns.TestKit.Define({
	putBack = function() local index = Entry() if index then C_Minimap.SetTracking(index, true) end end,
	name = "trackowed",
	key = "trackOwedTest",
	title = "Track Quest POIs: given back, repaired once, and on the Minimap page",
	about = "Off, a reload: it comes back on. Then the new box on the Minimap page. One Reload click; it stays on",
	files = { "UI/NodeSweep.lua", "Options.lua" },
	steps = {
		{ key = "cut", title = "the box off and owed, then reload",
			proven = "trackowed run qd7c3: given back after the reload", run = function(r)
			local index = Entry()
			if not index then return r:Skip("no Track Quest POIs entry on this character") end
			State(r, "as found")
			C_Minimap.SetTracking(index, false)
			ns.chardb.trackQuestOwed = true
			r:Sleep(1)
			r:Verdict(State(r, "cut") == false, "the box is off, as a cut-off search leaves it")
			r:WaitFor("Click Reload", { check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "back", title = "after the reload: on again",
			proven = "trackowed run qd7c3: given back after the reload", run = function(r)
			r:Sleep(6)
			r:Verdict(State(r, "after the reload") == true, "Track Quest POIs is back on")
			r:Verdict(ns.chardb.trackQuestOwed == nil, "nothing owed any more")
			r:Shot("the minimap with quest tracking back on")
		end },
		{ key = "stuck", title = "left off, nothing owed, then reload", proven = "trackowed run qb84d", run = function(r)
			local index = Entry()
			if not index then return r:Skip("no Track Quest POIs entry on this character") end
			r:Keep("quests", true)
			C_Minimap.SetTracking(index, false)
			ns.chardb.trackQuestOwed, ns.chardb.questPOIsRepaired = nil, nil
			r:Sleep(1)
			r:Verdict(State(r, "stuck") == false, "the box is off, as an older search left it")
			r:WaitFor("Click Reload", { check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "repaired", title = "after the reload: turned on once", proven = "trackowed run qb84d", run = function(r)
			r:Sleep(6)
			r:Verdict(State(r, "after the reload") == true, "Track Quest POIs was turned back on")
			r:Verdict(ns.chardb.questPOIsRepaired == true, "marked done for this character")
			r:Log("show every tracking option: " .. tostring(GetCVar("minimapTrackingShowAll")))
			-- (Which of the two the game saves it under: the account or this character.)
			r:Probe("minimapTrackedInfov4: value, default, per account, per character",
				C_CVar.GetCVarInfo, "minimapTrackedInfov4")
		end },
		{ key = "box", title = "the Minimap page's box: seen, unticked, ticked", proven = "trackowed run qb84d", run = function(r)
			r:Keep("quests", true)
			ns.OpenOptions("Minimap")
			ns.ShowHubPage("HUD:minimap")
			r:Sleep(1.5)
			local box = ns.questPOIFrame
			if not r:Require(box ~= nil and box:IsVisible(), "the box is on the Minimap page's Show tab") then return end
			local hits = r:Overlaps(box, SettingsPanel)
			r:Verdict(#hits == 0, "the box covers nothing: " .. table.concat(hits, ", "))
			r:Shot("the box under the minimap's rows", { behind = SettingsPanel })
			r:Verdict(box.check:GetChecked() and true or false, "it starts ticked")
			r:Verdict(Tick(r, "unticked") == false, "unticking it turns the game's setting off")
			r:Verdict(Tick(r, "ticked") == true, "ticking it turns it back on")
			ns.TestKit.CloseSettings()
		end },
	},
})
