-- A quest of yours heard as a dot (UI/NodeSweep.lua cursor.QuestDot), offline
-- (Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/dotquest.lua < /dev/null
-- The user 2026-12-03: Ping the dot it finds pinged a quest objective as ore
-- (a dot no name fits counted as the kind you track). Checks: the objective
-- lines as the minimap writes them ("- 0/12 Kobold Laborer slain"); a dot as
-- wide as a quest's title, or its title with the objectives, or with the
-- up/down arrow, is that quest; one an ore name fits isn't asked; a dot no
-- quest fits stays a dot; the widths are worked out again after the log
-- changes. Stand-in widths: the measure tooltip's widest line, 5 a letter
-- (the real ones are measured in game: /cine debug dotname questarea).
-- PASS or FAIL per check.
-- luacheck: ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local QUESTS = {
	{ title = "The Kobold Menace", id = 11, objectives = {
		{ text = "Kobold Laborer slain: 3/12", numFulfilled = 3, numRequired = 12, finished = false },
		{ text = "Kobold Worker slain: 10/10", numFulfilled = 10, numRequired = 10, finished = true } } },
	{ title = "Wolves Across the Border", id = 12, objectives = {
		{ text = "Tough Wolf Meat: 0/8", numFulfilled = 0, numRequired = 8, finished = false } } },
	-- (As Forever's log writes them, count first: run qb4f6.)
	{ title = "Stormwind Ho!", id = 13, objectives = {
		{ text = "0/10 Daggerspine Shorehunter slain", numFulfilled = 0, numRequired = 10, finished = false },
		{ text = "0/10 Daggerspine Siren slain", numFulfilled = 0, numRequired = 10, finished = false } } },
}
local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	GetNumGroupMembers = function() return 0 end
	C_QuestLog = C_QuestLog or {}
	C_QuestLog.GetNumQuestLogEntries = function() return #QUESTS end
	C_QuestLog.GetInfo = function(i) return QUESTS[i] and { title = QUESTS[i].title, questID = QUESTS[i].id } end
	C_QuestLog.IsComplete = function() return false end
	C_QuestLog.GetQuestObjectives = function(id)
		for _, quest in ipairs(QUESTS) do if quest.id == id then return quest.objectives end end
	end
end)
local db = ns.db
db.minimapDotNames = true
-- (The sweep's settings on, as a player whose sweep asks: UI Manager, its Minimap
-- page, Nearby Dots' tick. A new install has UI Manager off; the build ahead runs
-- only with them on since 2026-12-10, Tools/audits/2026-12-10-quest-warm-gates.md.)
db.handleFrames, db.showInMinimap, db.handleMinimap, db.minimapNodesByCursor = true, true, true, true

-- The measure tooltip: as wide as its widest line, 5 a letter; the minimap's
-- dot under the pointer is `under`.
local under = ""
local function Wide(text)
	local w = 0
	for line in (text .. "\n"):gmatch("(.-)\n") do w = math.max(w, #line * 5) end
	return w
end
ns.DotNameSize("x") -- (makes the measure tooltip)
local tip = _G.CinematicDotNameMeasure
Check("the measure tooltip is there", tip ~= nil)
local shown = ""
local measures = 0 -- (texts drawn in the measure tooltip: each a measure)
tip.SetText = function(_, text) shown, measures = text, measures + 1 end
tip.SetMinimapMouseover = function() shown = under end
tip.GetWidth = function() return Wide(shown) end
ns.DotQuestReset()
-- (The matching checks below on a whole list, as after the build ahead: the
-- few-texts-a-call build has its own checks at the end.)
ns.DotQuestWidths()

Check("objectives as the minimap writes them, count first, one a line",
	ns.DotQuestLines(11) == "- 3/12 Kobold Laborer slain|- 10/10 Kobold Worker slain", ns.DotQuestLines(11))
Check("...Forever's count-first text kept as it is",
	ns.DotQuestLines(13) == "- 0/10 Daggerspine Shorehunter slain|- 0/10 Daggerspine Siren slain", ns.DotQuestLines(13))

local function Dot(w) return { w = w, h = 1, fits = {} } end
local title = "Wolves Across the Border"
Check("a dot as wide as a title is that quest", ns.DotQuest(Dot(Wide(title))) == title, ns.DotQuest(Dot(Wide(title))))
local area = "The Kobold Menace\n- 3/12 Kobold Laborer slain"
Check("...its title and one objective (wider than the title)", ns.DotQuest(Dot(Wide(area))) == "The Kobold Menace",
	Wide(area))
for _, line in ipairs({ "- 0/10 Daggerspine Shorehunter slain", "- 0/10 Daggerspine Siren slain" }) do
	Check("each of a quest's areas, its own objective: " .. line,
		ns.DotQuest(Dot(Wide("Stormwind Ho!\n" .. line))) == "Stormwind Ho!")
end
Check("all objectives joined is not an area's", ns.DotQuest(Dot(Wide(area .. "\n- 10/10 Kobold Worker slain") + 7)) == nil)
Check("...with the up/down arrow", ns.DotQuest(Dot(Wide(title) + 120)) == title)
Check("three lines (many) is asked too", ns.DotQuest({ w = Wide(title), many = 3, fits = {} }) == title)
Check("a dot no quest fits stays a dot", ns.DotQuest(Dot(Wide(title) + 3)) == nil)
Check("an ore name fits: not asked",
	ns.DotQuest({ w = Wide(title), fits = { { { name = "Copper Vein", kind = "ore" } } } }) == nil)
under = area
Check("names off: the dot measured here", ns.DotQuest(nil) == "The Kobold Menace")
under = "Copper Vein"
Check("names off, an ore: not a quest", ns.DotQuest(nil) == nil)

-- The log changes: the objective moved on, worked out again.
QUESTS[1].objectives[1].text, QUESTS[1].objectives[1].numFulfilled = "Kobold Laborer slain: 12/12", 12
QUESTS[1].title = "The Kobold Menace Returns"
ns.DotQuestReset()
ns.DotQuestWidths()
local after = "The Kobold Menace Returns"
Check("after the log changes: the new title", ns.DotQuest(Dot(Wide(after))) == after)

-- Your target's mark (the game's hidden Target tracking entry, the user
-- 2026-12-05: the minimap came up for it): a dot as wide as your target's or
-- soft target's name is that mark, not a node; read again when it changes.
local unitNames = { softenemy = "Skeletal Warder" }
UnitName = function(unit) return unitNames[unit] end
wow.Fire("PLAYER_SOFT_ENEMY_CHANGED")
local mob = "Skeletal Warder"
Check("target: a dot as wide as your soft target's name is its mark", ns.DotTarget(Wide(mob)) == mob,
	ns.DotTarget(Wide(mob)))
Check("target: ...with the up/down arrow", ns.DotTarget(Wide(mob) + 120) == mob)
Check("target: a dot no target name fits stays a dot", ns.DotTarget(Wide(mob) + 3) == nil)
Check("target: no width, nothing", ns.DotTarget(nil) == nil)
unitNames = { target = "Divine Misconduct" }
Check("target: kept till an event says it changed", ns.DotTarget(Wide(mob)) == mob)
wow.Fire("PLAYER_TARGET_CHANGED")
Check("target: your hard target after PLAYER_TARGET_CHANGED", ns.DotTarget(Wide("Divine Misconduct")) == "Divine Misconduct")
Check("target: the old soft target gone", ns.DotTarget(Wide(mob)) == nil)
Check("target: its mark's kind reveals nothing", ns.NodeKind(ns.CURSOR_DOT_NAMES.target) == "target"
	and ns.NameRevealsMinimap(ns.CURSOR_DOT_NAMES.target, { list = { 0, 0 } }) == false)
unitNames = {}
wow.Fire("PLAYER_TARGET_CHANGED")
Check("target: none, nothing fits", ns.DotTarget(Wide("Divine Misconduct")) == nil)

-- The quest widths in fights and a few texts at a time (2026-12-08, /perf
-- forever-2026-12-07-1233: one call 26.5 ms in a fight, every quest text
-- measured after a kill moved the log). The game's timers queued here and run
-- by hand (C_Timer is looked up at each call, Modules.lua).
local timers = {}
C_Timer.After = function(seconds, fn) timers[#timers + 1] = { seconds, fn } end
local function RunTimers(max)
	local ran = 0
	while #timers > 0 and ran < (max or 100) do
		local t = table.remove(timers, 1)
		t[2]()
		ran = ran + 1
	end
	return ran
end
local lockdown, affecting = false, false
InCombatLockdown = function() return lockdown end
UnitAffectingCombat = function() return affecting end
-- (A log of 8 quests, 3 objectives each: 32 texts, none measured yet. Each
-- objective's name its own length, 7 letters apart: no two widths, nor one
-- and another with the 120 arrow, alike.)
local function FoeName(i, j) return "Big Foe" .. string.rep("x", (i * 3 + j) * 7) .. (" %d-%d slain"):format(i, j) end
for i = 1, 8 do
	local objectives = {}
	for j = 1, 3 do
		objectives[j] = { text = ("%s: 0/%d"):format(FoeName(i, j), 10 + j), numRequired = 10 + j,
			numFulfilled = 0, finished = false }
	end
	QUESTS[i] = { title = ("Big Quest %d"):format(i), id = 100 + i, objectives = objectives }
end
-- (A dot asked earlier in this file: the build ahead is on, its timer queued.)
-- (Other files' timers queue here too: the build ahead's is the one a second on.)
local function SecondOn()
	local n = 0
	for _, t in ipairs(timers) do if t[1] == 1 then n = n + 1 end end
	return n
end
wow.Fire("QUEST_LOG_UPDATE")
Check("built ahead: one timer, a second on", SecondOn() == 1, SecondOn())
wow.Fire("QUEST_LOG_UPDATE")
Check("built ahead: ...still one after a second update (a kill's burst)", SecondOn() == 1, SecondOn())
measures = 0
local list, current = ns.DotQuestWidthsNow()
Check("few at a time: a dot's call measures at most 3", measures <= 3 and measures > 0, measures)
Check("...the list in use kept till the new one is whole (the old log's quests)", not current
	and #list > 0 and not tostring(list[1].title):find("^Big Quest"), list[1] and list[1].title)
local steps = RunTimers()
_, current = ns.DotQuestWidthsNow()
Check("built ahead: whole after its steps, 3 measures a step", current and measures == 32 and steps >= 10,
	("%d measures, %d steps"):format(measures, steps))
local wide = "Big Quest 3\n- 0/12 " .. FoeName(3, 2)
Check("built ahead: an area matched", ns.DotQuest(Dot(Wide(wide))) == "Big Quest 3", Wide(wide))
Check("built ahead: nothing more due", #timers == 0, #timers)

-- In a fight: a kill moves the log; nothing measured, the list as it was.
affecting = true -- (in the fight, not yet locked down: the game's first moment of one)
QUESTS[3].objectives[2].text = FoeName(3, 2) .. ": 1/12"
wow.Fire("QUEST_LOG_UPDATE")
measures = 0
Check("fight: the area still matched on the list as the fight found it",
	ns.DotQuest(Dot(Wide(wide))) == "Big Quest 3")
Check("fight: nothing measured", measures == 0, measures)
RunTimers()
Check("fight: the build ahead waits for the fight's end", measures == 0, measures)
local _, inFight = ns.DotQuestWidthsNow()
Check("fight: the list not up to date meanwhile", inFight == false)
-- The fight over: built again ahead, the changed line its only measure.
affecting = false
wow.Fire("PLAYER_REGEN_ENABLED")
RunTimers()
_, current = ns.DotQuestWidthsNow()
Check("after the fight: built again, the changed line its one measure", current and measures == 1, measures)
local moved = "Big Quest 3\n- 1/12 " .. FoeName(3, 2)
Check("after the fight: the moved objective's area matched", ns.DotQuest(Dot(Wide(moved))) == "Big Quest 3")

-- The pretend mouse's sweep: not ready the moment you're in a fight, before
-- InCombatLockdown (the 26.5 ms point ran in that moment).
Minimap.UpdateMouseoverAtPoint = Minimap.UpdateMouseoverAtPoint or function() end
Minimap.SetUsingSoftCursor = Minimap.SetUsingSoftCursor or function() end
C_TooltipInfo = C_TooltipInfo or {}
C_TooltipInfo.GetMinimapMouseover = C_TooltipInfo.GetMinimapMouseover or function() end
affecting = true
Check("sweep: not ready in a fight before the lockdown", ns.DotSweepNotReady() == "in combat", ns.DotSweepNotReady())
ns.perfOld = { sweepLockdownOnly = true }
local okOld, whyOld = pcall(ns.DotSweepNotReady)
Check("sweep: ...the old way went on (ns.perfOld.sweepLockdownOnly)", not okOld or whyOld ~= "in combat", whyOld)
lockdown = true
ns.perfOld = nil
Check("sweep: locked down, not ready either way", ns.DotSweepNotReady() == "in combat")
lockdown = false
-- (The old way: whole, fights too.)
ns.perfOld = { questWidths = true }
QUESTS[5].objectives[1].text = FoeName(5, 1) .. ": 2/11"
wow.Fire("QUEST_LOG_UPDATE")
measures = 0
_, current = ns.DotQuestWidthsNow()
Check("old way (ns.perfOld.questWidths): whole at once in a fight", current and measures == 1, measures)
ns.perfOld = nil
affecting = false

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
