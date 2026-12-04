-- Tooltip cut's garbage (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/tooltipcutgarbage.lua < /dev/null
-- /perf 2026-12-04: the tooltip Show hook made 31 KB of garbage a second
-- (11 KB a call) on WoW Forever while a hovered mob's tooltip was refilled
-- (TOOLTIP_DATA_UPDATE, ~2.6 a second in a fight): every refill cut its lines
-- again, and each cut read the whole quest log again (a game table per entry),
-- made tables for its word lists and a closure for each line. Now the quest
-- titles are kept till QUEST_LOG_UPDATE, the lists and answers are kept, and
-- the reads are functions of their own (UI/TooltipParts.lua; ns.perfOld.tooltipCut
-- turns them all back). Fix card Tools/audits/2026-12-04-tooltip-cut-garbage.md.
-- Checks: every tooltip shape x every part taken out alone gives the same
-- lines cut, old and new (and the same twice in a row); a quest taken or given
-- up is known after QUEST_LOG_UPDATE; a cut makes a fraction of the old
-- garbage; a tooltip whose owner has no unit isn't asked for its data. Says
-- PASS or FAIL per check.

-- (The matrix's setup: tooltip lines, units, quest log, shapes.)
TOOLTIP_CUT_SETUP = true -- luacheck: ignore 111
local T = dofile("Tools/offline/tooltipcutmatrix.lua")("forever")
TOOLTIP_CUT_SETUP = nil -- luacheck: ignore 111
local ns, wow, CutOf, SHAPES, db = T.ns, T.wow, T.CutOf, T.BY_ID, T.ns.db

local fails, checks = 0, 0
local function Check(name, ok, detail)
	checks = checks + 1
	if not ok then fails = fails + 1 end
	if not ok or not name:find("^%[m%]") then
		print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
	end
end

ns.perfOld = ns.perfOld or {}
local function Both(shape)
	ns.perfOld.tooltipCut = true
	local old = CutOf(shape)
	ns.perfOld.tooltipCut = nil
	local new = CutOf(shape)
	return old, new
end

-- 1. Same lines cut, old and new: every shape, all shown, then each part taken out alone.
local combos, someCut = 0, 0
for _, shape in ipairs(T.SHAPES) do
	T.AllShown()
	local old, new = Both(shape)
	Check("[m] " .. shape.name .. ", all shown", old == new, old .. " vs " .. new)
	combos = combos + 1
	for _, part in ipairs(ns.TOOLTIP_PARTS) do
		T.AllShown()
		db["tooltipShow" .. part .. "First"] = false
		old, new = Both(shape)
		Check("[m] " .. shape.name .. ", " .. part .. " out", old == new, old .. " vs " .. new)
		combos = combos + 1
		if new ~= "" then someCut = someCut + 1 end
	end
	-- (twice in a row: the kept tables give the same answer the second time)
	T.AllShown()
	db.tooltipShowQuestFirst, db.tooltipShowLevelEnemyFirst = false, false
	local first = CutOf(shape)
	Check("[m] " .. shape.name .. ", same cut twice", first == CutOf(shape), first)
end
Check(("old and new cut the same lines: %d tooltips x parts, %d with lines cut"):format(combos, someCut),
	someCut >= 25, someCut)

-- Spot checks of what's cut (so the matrix isn't comparing two empty answers).
T.AllShown()
db.tooltipShowQuestFirst = false
Check("Quest out: the mob's quest and objective go", CutOf(SHAPES.mobquest) == "3,4", CutOf(SHAPES.mobquest))
Check("Quest out: Questie's titled quest goes", CutOf(SHAPES.questie) == "3,4", CutOf(SHAPES.questie))
Check("Quest out: a typed quest not in the log goes", CutOf(SHAPES.typedquest) == "2,3", CutOf(SHAPES.typedquest))
T.AllShown()
db.tooltipShowFactionEnemyFirst = false
Check("FactionEnemy out: Horde and PvP go", CutOf(SHAPES.hordeplayer) == "3,4", CutOf(SHAPES.hordeplayer))
T.AllShown()
db.tooltipShowLevelFirst = false
Check("Level out: an enemy's level stays (LevelEnemy's)", CutOf(SHAPES.blanks) == "", CutOf(SHAPES.blanks))
db.tooltipShowLevelEnemyFirst = false
Check("LevelEnemy out: blank lines under it go too", CutOf(SHAPES.blanks) == "2,3,4", CutOf(SHAPES.blanks))

-- 2. A quest taken or given up: known once the log says it changed.
T.AllShown()
db.tooltipShowQuestFirst = false
local NEW_QUEST = { unit = "mob", texts = { "Wolf", "Level 3", "Brand New Quest" } }
CutOf(NEW_QUEST)
T.titles[#T.titles + 1] = "Brand New Quest"
wow.Fire("QUEST_LOG_UPDATE")
Check("a quest taken is cut after QUEST_LOG_UPDATE", CutOf(NEW_QUEST) == "3", CutOf(NEW_QUEST))
table.remove(T.titles)
wow.Fire("QUEST_LOG_UPDATE")
Check("a quest given up is kept after QUEST_LOG_UPDATE", CutOf(NEW_QUEST) == "", CutOf(NEW_QUEST))

-- 3. Garbage a cut: the mob's tooltip refilled, 25 quests in the log.
local function KB(old)
	ns.perfOld.tooltipCut = old or nil
	T.Fill(SHAPES.mobquest)
	ns.TooltipLinesToCut(T.tooltip, 5, "mob")
	collectgarbage("collect")
	collectgarbage("stop")
	local before = collectgarbage("count")
	for _ = 1, 100 do ns.TooltipLinesToCut(T.tooltip, 5, "mob") end
	local kb = (collectgarbage("count") - before) / 100
	collectgarbage("restart")
	ns.perfOld.tooltipCut = nil
	return kb
end
local oldKB, newKB = KB(true), KB(false)
print(("KB a cut: old %.2f, new %.2f"):format(oldKB, newKB))
Check("a cut makes under a fifth of the old garbage", newKB * 5 <= oldKB, ("%.2f -> %.2f"):format(oldKB, newKB))
Check("a cut makes under 4 KB (the game's data table most of it)", newKB < 4, ("%.2f"):format(newKB))

-- 4. A tooltip whose owner has no unit (an action button's): not asked for its data.
local tooltip = T.tooltip
local button = CreateFrame("Button", nil, UIParent)
tooltip.GetOwner = function() return button end
T.Fill(SHAPES.itemhint)
T.dataAsks = 0
Check("owner with no unit: no unit", ns.TooltipFrameUnit(tooltip) == nil)
Check("owner with no unit: the data isn't asked for", T.dataAsks == 0, T.dataAsks)
button.unit = "party1"
T.Fill(SHAPES.partyshort)
Check("a unit frame's own unit tooltip: its unit", ns.TooltipFrameUnit(tooltip) == "party1")
T.Fill(SHAPES.itemhint)
Check("a unit frame's item tooltip: no unit", ns.TooltipFrameUnit(tooltip) == nil)
ns.perfOld.tooltipCut = true
Check("old: a unit frame's item tooltip: no unit", ns.TooltipFrameUnit(tooltip) == nil)
T.Fill(SHAPES.partyshort)
Check("old: a unit frame's own unit tooltip: its unit", ns.TooltipFrameUnit(tooltip) == "party1")
ns.perfOld.tooltipCut = nil

print(("%d checks, %s"):format(checks, fails == 0 and "ALL PASS" or (fails .. " FAILED")))
