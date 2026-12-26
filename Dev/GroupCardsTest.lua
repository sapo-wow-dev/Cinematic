-- /cine debug groupcards: the party and raid frames behind the Party & Raid Frames page (UI/GroupFrames.lua; the page's
-- own lines: Dev/ShowPagesTest.lua). Steps:
--   1 write   the game's Use Raid-Style Party Frames written (SaveLayouts +
--             SetActiveLayout on the active layout) and read back, then put back:
--             the probe, and what a preset layout answers
--   2 group   waits for a party or raid: the frames found on screen, the page's
--             Party line open, shot
-- Your choices are put back at the end. Into CinematicDB.groupCardsTestLog.
local _, ns = ...

local function PutBack(extra)
	local was = extra.raidStyleWas
	local Group = ns.GroupFrames
	if was ~= nil and Group.HasRaidStyle() and (ns.RaidStyleParty() and true or false) ~= was and not InCombatLockdown() then
		Group.SetRaidStyle(was)
	end
	if ns.BumpSettings then ns.BumpSettings() end
	return "the raid-style setting put back"
end

-- Whether the active Edit Mode layout is one of the game's own.
local function OnPreset()
	local manager = _G.EditModeManagerFrame
	if not (manager and manager.IsActiveLayoutPreset) then return false end
	local ok, preset = pcall(manager.IsActiveLayoutPreset, manager)
	return ok and preset == true
end

local function CanWrite(r)
	local Group = ns.GroupFrames
	if ns.noRealLayout then return r:Skip("offline: no real Edit Mode or popups (partytagmatrix.lua has the write)") end
	if not Group.HasRaidStyle() then return r:Skip("this client has no such setting") end
	if InCombatLockdown() then return r:Skip("in a fight: the game won't change it") end
	if Group.PadKeepsRaidStyle() then return r:Skip("the gamepad interface keeps it on") end
	return true
end

ns.TestKit.Define({
	name = "groupcards",
	key = "groupCardsTest",
	title = "Party & raid frames",
	about = "The game's raid-style setting written and put back, the frames found on screen in a group",
	needs = "A party or raid for step 2 (a follower dungeon works)",
	gamepad = false,
	context = function()
		return ("raid-style party %s, party addon %s, raid addon %s, Heal Vision %s / frames %s, layout %s%s"):format(
			tostring(ns.RaidStyleParty()), tostring(ns.PartyStandIn()), tostring(ns.RaidStandIn()),
			tostring(ns.HealVisionAny and ns.HealVisionAny() or false),
			tostring(ns.HealVisionFramesOn and ns.HealVisionFramesOn() or false),
			tostring(ns.ActiveLayoutName and ns.ActiveLayoutName()), OnPreset() and " (a preset)" or "")
	end,
	putBack = PutBack,
	settings = { "raidStylePartySame", "handleHealVision" },
	files = { "UI/GroupFrames.lua", "Options.lua", "Core.lua" },
	steps = {
		{ key = "write", title = "the game's raid-style setting written", handsOff = true, run = function(r)
			if not CanWrite(r) then return end
			local Group = ns.GroupFrames
			local was = ns.RaidStyleParty() and true or false
			r:Keep("raidStyleWas", was)
			r:Log(("layout %s, preset %s, raid-style %s"):format(tostring(ns.ActiveLayoutName and ns.ActiveLayoutName()),
				tostring(OnPreset()), tostring(was)))
			local ok, why = Group.SetRaidStyle(not was)
			r:Log(("write %s: ok %s, why %s"):format(tostring(not was), tostring(ok), tostring(why)))
			if not ok then
				r:Verdict(why == "preset" and OnPreset() and (ns.RaidStyleParty() and true or false) == was,
					("refused (%s), nothing changed, layout is a preset: %s"):format(tostring(why), tostring(OnPreset())))
				r:Log("a preset can't be written: the card says so, " .. Group.WhyNot(why))
				return
			end
			r:Sleep(2)
			r:Verdict((ns.RaidStyleParty() and true or false) == not was,
				("read back after 2 s: raid-style %s, wanted %s"):format(tostring(ns.RaidStyleParty()), tostring(not was)))
			Group.SetRaidStyle(was)
			r:Sleep(2)
			r:Verdict((ns.RaidStyleParty() and true or false) == was,
				("put back: raid-style %s, was %s"):format(tostring(ns.RaidStyleParty()), tostring(was)))
		end },
		{ key = "group", title = "the frames found in a group", run = function(r)
			if not IsInGroup() then
				r:WaitFor("Join a party or raid (a follower dungeon works). It goes on by itself.",
					{ check = function() return ns.Flag(IsInGroup()) end })
			end
			r:Sleep(3) -- (the frames scanned)
			local Group = ns.GroupFrames
			local kind = IsInRaid() and "raid" or "party"
			local now = Group.Now()
			local entry = Group.Entry(Group.PartyPage())
			r:Log(("in a %s, %d members: Now() %s, frame %s of row %s"):format(kind, GetNumGroupMembers(),
				tostring(now), tostring(entry and entry.name), tostring(entry and entry.group)))
			r:Verdict(now ~= nil, "frames with your group found on screen: " .. tostring(now))
			ns.OpenOptions("HUD:party")
			r:Sleep(0.8)
			local P = ns.showPages["HUD:party"]
			local id = now == "raid" and "raidplayers" or Group.PartyPage() == "rsparty" and "rspartyplayers" or "party"
			P.OpenLine(id)
			r:Sleep(0.5)
			r:Verdict(P.lineOf[id] and P.lineOf[id]:IsVisible() or false, "its line is on the page: " .. id)
			r:Shot("in a group, its line open", { behind = SettingsPanel })
		end },
	},
})
