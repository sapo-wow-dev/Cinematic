-- The minimap's quest area look standing still (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/questlookidle.lua < /dev/null
-- 2026-12-02 (run qdb57): each look (NodeSweep.lua QuestsOnMinimap) made ~21 KB
-- of the game's tables every 1.5 s standing still, a quarter of our garbage.
-- Now it looks again only when something it goes by changed. Checks, with a
-- quest area on the minimap (Wetlands-like, WoW Forever's client without the
-- cursor sweep's answer): standing still 30 s, a look at the start and one
-- every 10 s (was every 1.5 s), the minimap held up all through; moving, a
-- look every 1.5 s as before, and one more after you stop; a quest log
-- change, a zone change and the minimap's zoom each bring a look at once (on
-- the 1.5 s pace); a Reveal box unticked and ticked again, a fresh look; the
-- quest gone (turned in), the next look lets the minimap go.
-- Says PASS or FAIL per check. (Optional first argument: another .toc.)
-- luacheck: push ignore 111 112 113
CinematicDB = { profile = "Cinema", liveProfile = "Cinema", handleMinimap = true, minimapRevealAreas = true,
	minimapRevealTurnIns = true }
-- luacheck: pop
local looks, questUp = 0, true
-- luacheck: push ignore 111 112 113
worldReads, MAPS = 0, { [1437] = { 3000, 2000, -1500, -1000 }, [1438] = { -400, 800, -2200, -1600 } }
-- luacheck: pop
local ns, wow = dofile("Tools/offline/load.lua")("forever", arg and arg[1], function()
	-- luacheck: push ignore 111 112 113 121 122
	GetBuildInfo = function() return "1.60.1", "71139", "", 16001 end
	C_QuestLog = C_QuestLog or {}
	C_QuestLog.GetQuestsOnMap = function()
		looks = looks + 1
		return QUESTS or questUp and { { questID = 101, x = 0.5, y = 0.5 } } or {}
	end
	C_QuestLog.GetTitleForQuestID = function() return "Quest in the area" end
	-- (Super tracked: only that quest's area is drawn on Forever's minimap,
	-- rule forever.minimap.supertrack-rim-arrow; Tools/offline/questareasupertrack.lua.)
	C_SuperTrack = C_SuperTrack or {}
	C_SuperTrack.GetSuperTrackedQuestID = function() return 101 end
	-- (102 a finished one: its turn-in shows without super tracking.)
	C_QuestLog.IsComplete = function(id) return id == 102 end
	C_Map = C_Map or {}
	C_Map.GetBestMapForUnit = function() return MAP_NOW or 1437 end
	C_Map.GetPlayerMapPosition = function() return { x = 0.5, y = 0.5 } end
	-- (A map spot's world place: yards along swapped axes, as the game's,
	-- one sum per map; each answer a new table, as the game's vectors. You
	-- and the quest's spot at the same place: it's on the minimap.)
	C_Map.GetWorldPosFromMapPos = function(mapID, at)
		worldReads = worldReads + 1
		local m = MAPS[mapID]
		local x, y = m[1] + m[3] * at.y, m[2] + m[4] * at.x
		if SECRET_CORNER and at.x == 1 and at.y == 0 then x = SECRET_CORNER end
		return 0, { x = x, y = y }
	end
	UnitOnTaxi = function() return false end
	-- (Your place in yards; nil as in an instance, the start.)
	UnitPosition = function() if HERE then return HERE[1], HERE[2] end end
	C_Minimap = C_Minimap or {}
	C_Minimap.GetViewRadius = function() return 200 end
	-- (Always ours: the stand-in answers any unknown global with a stub.)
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

Check("built as the quest log client (no cursor sweep answer)", ns.CanRevealQuestsOnly and ns.CanRevealQuestsOnly())
Check("the look's state is reachable", type(ns.questLook) == "table" and type(ns.questLook.Due) == "function")

local now = 1000
-- Frames 0.1 s apart for the seconds given; whether the minimap was held up on every one.
local function Play(seconds)
	local allUp = true
	for _ = 1, math.floor(seconds * 10 + 0.5) do
		now = now + 0.1
		if not ns.IsMinimapRevealed(now) then allUp = false end
	end
	return allUp
end

-- (The hold's end booked as a wake for the frames' pass, Core.lua's
-- ns.WakeFramesAt: counted by its label. Held at every pass, a wake at its
-- end ran a pass every 3 s that renewed it, runs q665d and q5703.)
local holdWakes = 0
local WakeFramesAt = ns.WakeFramesAt
ns.WakeFramesAt = function(t, why)
	if why == "end: minimap hold" then holdWakes = holdWakes + 1 end
	return WakeFramesAt(t, why)
end
ns.playerMoving = false
looks = 0
Play(1)
holdWakes = 0
local up = Play(29)
Check("standing still 30 s: a look at the start and one each 10 s, not each 1.5 s", looks >= 3 and looks <= 4,
	looks .. " looks")
Check("standing still: the quest area holds the minimap up on every frame", up)
Check("standing still, held: no wake at the hold's end (it's renewed at every pass)", holdWakes == 0,
	holdWakes .. " booked")

looks = 0
ns.playerMoving = true
Play(6)
local moving = looks
ns.playerMoving = false
Play(3)
Check("moving 6 s: a look each 1.5 s, as before", moving >= 3 and moving <= 5, moving .. " looks")
Check("stopping: one more look after", looks == moving + 1, (looks - moving) .. " after the stop")

for _, event in ipairs({ "QUEST_LOG_UPDATE", "ZONE_CHANGED_NEW_AREA", "MINIMAP_UPDATE_ZOOM" }) do
	Play(2)
	looks = 0
	wow.Fire(event)
	Play(2)
	Check(event .. ": a look at once", looks == 1, looks .. " looks in 2 s")
end

Play(2)
looks = 0
ns.db.minimapRevealAreas = false
Play(2)
ns.db.minimapRevealAreas = true
Play(2)
Check("a Reveal box changed: fresh looks", looks >= 1, looks .. " looks")

-- Moving in a few yards (a fight, 2026-12-03 /perf: 23 KB a look every 1.5 s,
-- 11.6 KB a second): looked at again only 20 yards from where it last
-- looked, or by the 10 s look; moving farther, at once (on the 1.5 s pace);
-- your place unreadable (an instance), every 1.5 s as before.
-- luacheck: push ignore 111 112 113
HERE = { 100, 100 }
ns.playerMoving = false
Play(3)
looks = 0
ns.playerMoving = true
for i = 1, 300 do
	HERE = { 100 + 5 * math.sin(i / 7), 100 + 5 * math.cos(i / 5) } -- (circling within 10 yards)
	now = now + 0.1
	ns.IsMinimapRevealed(now)
end
Check("moving 30 s within 10 yards: a look each 10 s, not each 1.5 s", looks >= 2 and looks <= 4, looks .. " looks")
looks = 0
HERE = { 130, 100 }
Play(2)
Check("moving 30 yards off: a look at once", looks == 1, looks .. " looks in 2 s")
looks = 0
ns.playerMoving = false
Play(3)
Check("stopping after moving near: one more look", looks == 1, looks .. " looks")
HERE = nil
looks = 0
ns.playerMoving = true
Play(6)
ns.playerMoving = false
Check("moving where your place can't be read: a look each 1.5 s, as before", looks >= 3 and looks <= 5,
	looks .. " looks")
Play(3)
-- luacheck: pop

questUp = false
wow.Fire("QUEST_LOG_UPDATE")
holdWakes = 0
Play(2)
Check("the quest gone: the hold's end booked as a wake (the pass comes to let it go)", holdWakes >= 1,
	holdWakes .. " booked")
local stillUp = ns.IsMinimapRevealed(now)
Play(40)
Check("the quest gone: the minimap's let go after its hold", not ns.IsMinimapRevealed(now),
	"up right after: " .. tostring(stillUp))

-- A map spot's world place from the map's corners, read once per map
-- (questLook.Corners): each game answer was a new ~2.5 KB vector, 2 + one a
-- quest each look, ~85% of a look's 17.7 KB (2026-12-04 /perf). The same
-- places as asking the game for each spot (ns.perfOld.questCorners); no game
-- call per look once a map's corners are kept; another map, its own three; a
-- corner unreadable (secret), none kept and each spot asked as before; the
-- same quests found near and far.
-- luacheck: push ignore 111 112 113 121 122
local look = ns.questLook
local function Old(fn)
	ns.perfOld = { questCorners = true }
	local a, b = fn()
	ns.perfOld = nil
	return a, b
end
local same, worst = true, 0
for _, map in ipairs({ 1437, 1438 }) do
	local corners = look.Corners(map)
	for i = 0, 10 do
		for j = 0, 10 do
			local x, y = i / 10, (j * 7 % 11) / 10
			local nx, ny = look.World(map, x, y, corners)
			local ox, oy = Old(function() return look.World(map, x, y, look.Corners(map)) end)
			local off = math.max(math.abs(nx - ox), math.abs(ny - oy))
			if off > worst then worst = off end
			if off > 1e-6 then same = false end
		end
	end
end
Check("the corners give each spot's world place as the game does", same, ("worst %.2g yd"):format(worst))
MAP_NOW, questUp = 1437, true
QUESTS = { { questID = 101, x = 0.5, y = 0.5 }, { questID = 102, x = 0.52, y = 0.51 }, { questID = 103, x = 0.9, y = 0.1 } }
look.corners, look.cornerReads = nil, 0
wow.Fire("QUEST_LOG_UPDATE")
Play(2)
worldReads = 0
for _ = 1, 3 do
	wow.Fire("QUEST_LOG_UPDATE")
	Play(2)
end
Check("corners kept: no game call for a spot's place in a look", worldReads == 0 and look.cornerReads == 1,
	worldReads .. " calls, corners read " .. look.cornerReads .. " times")
local found = look.found
local oldFound = Old(function()
	wow.Fire("QUEST_LOG_UPDATE")
	Play(2)
	return look.found
end)
Check("the same quests found on the minimap as asking the game for each", found == oldFound and found ~= nil,
	tostring(found) .. " / " .. tostring(oldFound))
-- (Two quests near (yards apart), one far: 0.4 of the map off.)
Check("near ones found, the far one not", found == "Quest in the area, Quest in the area", tostring(found)
	.. " / " .. tostring(ns.QuestRevealReport()))
Check("the report gives the far one's yards (721)", tostring(ns.QuestRevealReport()):find("area, 721 yd)", 1, true)
	~= nil)
MAP_NOW, worldReads = 1438, 0
wow.Fire("ZONE_CHANGED_NEW_AREA")
Play(2)
Check("another map: its own three corners read", worldReads == 3 and look.corners and look.corners.map == 1438,
	worldReads .. " calls")
issecretvalue = function(v) return v == "secret" end
SECRET_CORNER, look.corners, worldReads = "secret", nil, 0
wow.Fire("QUEST_LOG_UPDATE")
Play(2)
Check("a corner unreadable: none kept, each spot asked as before", look.corners == nil and worldReads >= 2 + 3,
	worldReads .. " calls")
SECRET_CORNER, issecretvalue, QUESTS, MAP_NOW = nil, nil, nil, nil
-- Garbage a look (collection paused), the game's vectors as a fresh table
-- each: with the corners kept, none.
local function LookKB()
	collectgarbage("collect")
	collectgarbage("stop")
	local before = collectgarbage("count")
	for _ = 1, 50 do
		wow.Fire("QUEST_LOG_UPDATE")
		now = now + 1.6
		ns.IsMinimapRevealed(now)
	end
	local made = collectgarbage("count") - before
	collectgarbage("restart")
	return made
end
QUESTS = { { questID = 101, x = 0.5, y = 0.5 }, { questID = 102, x = 0.52, y = 0.51 }, { questID = 103, x = 0.9, y = 0.1 } }
LookKB() -- (the corners read once, first)
worldReads = 0
local kbNew = LookKB()
local readsNew = worldReads
worldReads = 0
local kbOld = Old(function() return LookKB() end)
Check("a look asks the game for no place (old: 2 + one a quest)", readsNew == 0 and worldReads == 50 * 4,
	readsNew .. " vs " .. worldReads .. " in 50 looks")
Check("a look makes less garbage", kbNew < kbOld, ("%.1f KB vs %.1f in 50 looks"):format(kbNew, kbOld))
QUESTS = nil

-- The next look from the minimap's own timer (UI/NodeSweep.lua cursor.ArmDue),
-- not a whole frames pass woken for it (3.1-3.2 ms each, every 1.5 s moving:
-- druid run qa815, 2026-12-04). The pass asks once; then, with no more
-- passes, moving 6 s: the timer looks each 1.5 s, books no pass wake for
-- it, and wakes the pass only when what it found changed (the quest gone).
-- ns.perfOld.minimapWake: the pass woken, as before.
local timers = {}
GetTime = function() return now end
C_Timer.After = function(seconds, fn) timers[#timers + 1] = { at = now + seconds, fn = fn } end
local lookWakes = 0
ns.WakeFramesAt = function(t, why)
	if why == "end: minimap quest look due" then lookWakes = lookWakes + 1 end
	return WakeFramesAt(t, why)
end
-- Time going by 0.1 s a frame, no frames pass: only the timers come.
local function TimersOnly(seconds)
	for _ = 1, math.floor(seconds * 10 + 0.5) do
		now = now + 0.1
		local due = timers
		timers = {}
		for _, timer in ipairs(due) do
			if timer.at <= now + 1e-9 then timer.fn() else timers[#timers + 1] = timer end
		end
	end
end
HERE, questUp = nil, true
ns.playerMoving = false
wow.Fire("QUEST_LOG_UPDATE")
Play(3)
ns.playerMoving = true
ns.IsMinimapRevealed(now) -- (the pass asks, moving)
looks, lookWakes, ns.framesWake = 0, 0, nil
TimersOnly(6)
Check("moving 6 s, no pass: the timer looks each 1.5 s", looks >= 3 and looks <= 5, looks .. " looks")
Check("moving: no pass booked for the next look", lookWakes == 0, lookWakes .. " booked")
Check("the same quest found each look: the pass not woken", ns.framesWake == nil, tostring(ns.framesWake))
questUp = false
TimersOnly(2)
Check("the quest gone, found by the timer's look: the pass woken", ns.framesWake == "minimap quest look changed",
	tostring(ns.framesWake))
ns.framesWake, questUp = nil, true
-- (Not asked at the last pass (the Minimap page off, out of CineMode...): the timer does nothing.)
ns.DotNameUnasked(now + 0.05)
looks = 0
TimersOnly(4)
Check("the last pass didn't ask: no look from the timer", looks == 0, looks .. " looks")
ns.perfOld = { minimapWake = true }
lookWakes = 0
ns.IsMinimapRevealed(now)
Play(3)
ns.perfOld = nil
Check("the old way (ns.perfOld.minimapWake): the pass booked for the next look", lookWakes >= 1, lookWakes .. " booked")
ns.playerMoving = false
-- luacheck: pop

print(fails == 0 and "ALL PASSED" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
