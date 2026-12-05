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
tip.SetText = function(_, text) shown = text end
tip.SetMinimapMouseover = function() shown = under end
tip.GetWidth = function() return Wide(shown) end
ns.DotQuestReset()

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

print(fails == 0 and "ALL PASS" or (fails .. " FAIL"))
os.exit(fails == 0 and 0 or 1)
