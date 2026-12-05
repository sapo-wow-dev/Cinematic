-- Quest areas counts only the super tracked quest (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/questareasupertrack.lua < /dev/null
-- WoW Forever's minimap draws an unfinished quest's area only for the super
-- tracked quest; off the minimap, a gold arrow on its rim points to it
-- instead (rule forever.minimap.supertrack-rim-arrow, runs q7525, q6808,
-- q183a, 2026-12-05). Before, every unfinished quest whose spot was within
-- the view (+25 yd) counted: in Stranglethorn Tiger Mastery (91 yd) and
-- Panther Mastery (180 yd) kept the minimap up with nothing drawn on it but
-- the arrow for Special Forces. Checks (NodeSweep.lua QuestsOnMinimap):
-- that case brings nothing up; the super tracked one near does; super
-- tracked far but you inside its area does (its area reaches far past its
-- spot: drawn around you at 346 yd); far and outside doesn't; a finished
-- quest's turn-in near does without super tracking; none super tracked,
-- nothing unfinished counts; the report says "not drawn"; a super tracking
-- change brings a fresh look. Says PASS or FAIL per check.
-- luacheck: push ignore 111 112 113
CinematicDB = { profile = "Cinema", liveProfile = "Cinema", handleMinimap = true, minimapRevealAreas = true,
	minimapRevealTurnIns = true }
-- luacheck: pop
local quests, done, super, inside = {}, {}, 0, {}
local titles = { [185] = "Tiger Mastery", [190] = "Panther Mastery", [574] = "Special Forces", [210] = "Krazek's Cookery" }
local ns, wow = dofile("Tools/offline/load.lua")("forever", arg and arg[1], function()
	-- luacheck: push ignore 111 112 113 121 122
	GetBuildInfo = function() return "1.60.1", "71309", "", 16001 end
	C_QuestLog = C_QuestLog or {}
	C_QuestLog.GetQuestsOnMap = function() return quests end
	C_QuestLog.GetTitleForQuestID = function(id) return titles[id] or tostring(id) end
	C_QuestLog.IsComplete = function(id) return done[id] == true end
	C_SuperTrack = C_SuperTrack or {}
	C_SuperTrack.GetSuperTrackedQuestID = function() return super end
	C_Map = C_Map or {}
	C_Map.GetBestMapForUnit = function() return 1434 end
	C_Map.GetPlayerMapPosition = function() return { x = 0.5, y = 0.5 } end
	-- (One map unit = 1000 yards both ways: a spot's yards are easy to set.)
	C_Map.GetWorldPosFromMapPos = function(_, at) return 0, { x = at.x * 1000, y = at.y * 1000 } end
	C_Minimap = C_Minimap or {}
	C_Minimap.GetViewRadius = function() return 233 end
	C_Minimap.IsInsideQuestBlob = function(id) return inside[id] == true end
	CreateVector2D = function(x, y)
		return { x = x, y = y, SetXY = function(self, a, b) self.x, self.y = a, b end }
	end
	Minimap.AdjustPointsOffset = Minimap.AdjustPointsOffset or function() end
	Minimap.SetIconScale = Minimap.SetIconScale or function() end
	-- luacheck: pop
end)

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- A quest yards north of you.
local function Quest(id, yards) return { questID = id, x = 0.5 + yards / 1000, y = 0.5 } end
local function Found()
	local wanted = ns.questLook.Look()
	table.sort(wanted)
	return table.concat(wanted, ", ")
end

Check("built as the quest log client (no cursor sweep answer)", ns.CanRevealQuestsOnly and ns.CanRevealQuestsOnly())

-- The Stranglethorn case: two unfinished near, the super tracked one far.
quests, super = { Quest(185, 91), Quest(190, 180), Quest(574, 729) }, 574
Check("near quests not super tracked: nothing (the game draws only the arrow)", Found() == "", Found())
super = 190
Check("the super tracked one near: it", Found() == "Panther Mastery", Found())
quests = { Quest(190, 346) }
Check("super tracked, its spot far, you outside its area: nothing", Found() == "", Found())
inside[190] = true
Check("super tracked, its spot far, you inside its area: it", Found() == "Panther Mastery", Found())
inside[190] = nil
super = 0
quests, done = { Quest(185, 91), Quest(210, 150) }, { [210] = true }
Check("none super tracked: only the finished one's turn-in", Found() == "Krazek's Cookery", Found())
super = 185
done[210] = nil
quests = { Quest(185, 91), Quest(190, 180) }
local _, report = ns.questLook.Look(true)
Check("the report says which is drawn", report and report:find("Tiger Mastery (area, 91 yd, super tracked, reveals)", 1, true)
	and report:find("Panther Mastery (area, 180 yd, not drawn)", 1, true), report)

-- A change of super tracking brings a fresh look (no other event tells).
ns.questLook.dirty = false
wow.Fire("SUPER_TRACKING_CHANGED")
Check("super tracking changed: looked at again", ns.questLook.dirty == true)

-- The Why page's line names what keeps the minimap up (it said "something a
-- Reveal box looks for is near you").
ns.MinimapRevealWhy = function() return true, "Tiger Mastery", false, "quest" end
local line = ns.WhyTriggerNowForTest and ns.WhyTriggerNowForTest("tracking")
Check("the Why line names the quest", line and line:find("Tiger Mastery", 1, true) ~= nil, line)

print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
