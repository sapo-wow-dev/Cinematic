-- DungeonJournal (folder ForeverDungeonJournal): its ready recipe and
-- /cine debug djsupport, Support/ForeverDungeonJournal.lua in game. Hands off.
--   1 up      two dungeons tracked, its own test run in the run tracker, the
--             arrow set: four frames up
--   2 cine    CineMode on: each faded by us and off the screen; the run
--             tracker's click buttons stand in for it
-- (The rows bringing them back: the addon kit's rows stage.)
-- Into CinematicDB.djSupportTestLog. Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps

local ADDON = "ForeverDungeonJournal"
local FRAMES = {
	{ key = "djQuests", name = ADDON .. "QuestTracker" },
	{ key = "djQuests", name = ADDON .. "QuestTracker2" },
	{ key = "djRun", name = ADDON .. "RunTracker" },
	{ key = "djArrow", name = ADDON .. "Arrow" },
}

local function FDJ() return rawget(_G, "ForeverDungeonJournal_NS") end
local function Tracked()
	local db = rawget(_G, "ForeverDungeonJournalCharacterDB")
	local set, count = {}, 0
	for _, name in ipairs(db and db.trackedDungeons or {}) do set[name] = true count = count + 1 end
	return set, count
end

local function Spot()
	local map = C_Map.GetBestMapForUnit("player")
	return map and { mapID = map, x = 0.5, y = 0.5, name = "Test spot" }
end

ns.TestKit.DefineAddonReady(ADDON, {
	about = "two dungeons tracked, a test run in its run tracker, its arrow set",
	ready = function()
		for _, frame in ipairs(FRAMES) do
			local f = rawget(_G, frame.name)
			if not (f and f:IsShown()) then return false, frame.name .. " isn't up" end
		end
		return true
	end,
	make = function(r)
		local fdj = FDJ()
		if not (fdj and fdj.ToggleQuestTracking and fdj.DB) then return end
		local already, count = Tracked()
		local dungeons = {}
		for name, d in pairs(fdj.DB) do
			if type(name) == "string" and not already[name] and type(d) == "table" and not d.previewOnly
				and d.quests and #d.quests > 0 and d.bosses and #d.bosses > 0 then
				dungeons[#dungeons + 1] = name
			end
		end
		table.sort(dungeons)
		local added = {}
		r:Keep("djTracked", added)
		for i = 1, math.max(0, 2 - count) do
			if not dungeons[i] then break end
			added[#added + 1] = dungeons[i]
			fdj.ToggleQuestTracking(dungeons[i])
			r:Log("tracked " .. dungeons[i])
			r:Sleep(1)
		end
		if dungeons[1] and fdj.UpdateRunTracker then
			r:Keep("djRun", true)
			fdj.testRun = { test = true, blank = true, id = -999, dungeon = dungeons[1], created = time(), kills = {} }
			fdj.UpdateRunTracker()
			r:Sleep(1)
		end
		local spot = Spot()
		if spot and fdj.SetWaypointArrow then
			r:Keep("djArrow", spot)
			r:Keep("djManual", fdj.ARROW_MANUAL and true or false)
			fdj.ARROW_MANUAL = true
			fdj.SetWaypointArrow(spot)
			r:Sleep(1)
		end
	end,
	putBack = function(extra)
		local fdj = FDJ()
		if not fdj then return end
		if extra.djArrow then
			fdj.ClearWaypointArrow(extra.djArrow)
			fdj.ARROW_MANUAL = extra.djManual or nil
		end
		if extra.djRun then
			fdj.testRun = nil
			fdj.UpdateRunTracker()
		end
		local tracked = Tracked()
		for _, name in ipairs(extra.djTracked or {}) do
			if tracked[name] then fdj.ToggleQuestTracking(name) end
		end
	end,
})

local function Line(r, name)
	local f = rawget(_G, name)
	if not f then r:Log(name .. ": not made") return nil end
	r:Log(("%s: visible=%s alpha=%.2f effective=%.2f faded-by-us=%s mouseover=%s"):format(name, tostring(f:IsVisible()),
		f:GetAlpha(), f:GetEffectiveAlpha(), tostring(ns.IsFaded(f)), tostring(f:IsMouseOver())))
	return f
end

ns.TestKit.Define({
	name = "djsupport",
	key = "djSupportTest",
	title = "DungeonJournal support",
	about = "DungeonJournal's trackers and arrow hide in CineMode (hands off)",
	cineMode = true,
	addons = { ADDON },
	files = { "Support/ForeverDungeonJournal.lua", "Frames.lua" },
	putBack = function(extra)
		if extra.cine ~= nil and (ns.IsCineModeOn() and true or false) ~= extra.cine then
			Cinematic_ToggleCineMode()
		end
		return "CineMode as before"
	end,
	steps = {
		{ key = "up", title = "its frames up", run = function(r)
			r:AddonReady(ADDON)
			for _, frame in ipairs(FRAMES) do
				local f = rawget(_G, frame.name)
				r:Verdict(f ~= nil and f:IsShown(), frame.name .. " is up")
			end
		end },
		{ key = "cine", title = "CineMode hides them", run = function(r)
			if not Steps.Cine(r, true, { keep = "cine" }) then return end
			r:Sleep(ns.SCAN_INTERVAL + 2)
			for _, frame in ipairs(FRAMES) do
				local f = Line(r, frame.name)
				if f then
					r:Verdict(ns.IsFaded(f) and f:GetEffectiveAlpha() < 0.05, frame.name .. " hidden in CineMode")
				end
			end
			local buttons, standing = 0, 0
			for i = 1, 20 do
				for _, kind in ipairs({ "BossTarget", "RareTarget" }) do
					local button = rawget(_G, ADDON .. kind .. i)
					if button then
						buttons = buttons + 1
						if ns.hoverStandIn[button] == rawget(_G, ADDON .. "RunTracker") then standing = standing + 1 end
					end
				end
			end
			if buttons == 0 then
				r:Skip("the run tracker made no click buttons")
			else
				r:Verdict(standing == buttons, ("%d of %d click buttons stand in for the run tracker"):format(standing, buttons))
			end
			r:Shot("CineMode on: trackers and arrow hidden")
		end },
	},
})
