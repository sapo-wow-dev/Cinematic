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

-- 5. The parts kept per unit (2026-12-04): a refill of the same unit's same
-- lines takes the parts kept from its last cut, without asking the game for
-- the tooltip's data again; anything that could change a part forgets them.
tooltip.GetOwner = nil
local K = ns.TooltipKeptParts
Check("the kept parts are there", type(K) == "table")
local function Kept(old)
	ns.perfOld.tooltipPartsKept = old or nil
	local mob = SHAPES.mobquest
	local count = T.Fill(mob)
	local first = CutOf(mob)
	local hits, asks = K.hits, T.dataAsks
	local again = CutOf(mob)
	local r = { first = first, again = again, hit = K.hits > hits, asks = T.dataAsks - asks }
	ns.TooltipLinesToCut(T.tooltip, count, "mob")
	collectgarbage("collect")
	collectgarbage("stop")
	local before = collectgarbage("count")
	local t = os.clock()
	for _ = 1, 1000 do ns.TooltipLinesToCut(T.tooltip, count, "mob") end
	r.ms = (os.clock() - t) -- (1000 cuts' seconds = ms a cut)
	r.kb = (collectgarbage("count") - before) / 1000
	collectgarbage("restart")
	ns.perfOld.tooltipPartsKept = nil
	return r
end
T.AllShown()
db.tooltipShowQuestFirst = false
local was, now = Kept(true), Kept(false)
print(("a refill of the same lines: %.4f -> %.4f ms (offline), %.2f -> %.2f KB a cut"):format(was.ms, now.ms,
	was.kb, now.kb))
Check("kept: the same lines cut as worked out each time", now.again == was.again and now.again == "3,4",
	now.again .. " vs " .. was.again)
Check("kept: the second cut took the kept parts", now.hit)
Check("kept: and didn't ask for the tooltip's data", now.asks == 0, now.asks)
Check("perfOld.tooltipPartsKept: never kept, asked each time", not was.hit and was.asks == 1, was.asks)
Check("kept: a cut makes under half the garbage", now.kb * 2 <= was.kb, ("%.2f -> %.2f"):format(was.kb, now.kb))

-- What forgets them, or doesn't fit them:
local function Hits(f)
	local h = K.hits
	f()
	return K.hits - h
end
local mob = SHAPES.mobquest
local got
CutOf(mob)
-- a setting: the parts fit, the columns are read again
db.tooltipShowQuestFirst = true
Check("a column ticked again: the kept parts used", Hits(function() got = CutOf(mob) end) == 1)
Check("  (Quest shown: nothing cut)", got == "", got)
db.tooltipShowQuestFirst = false
-- an objective counted up: one line's text changed
local counted = { unit = "mob", texts = { "Defias Bandit", "Level 12 Humanoid", "Quest number 9",
	" - Red Bandana: 4/10", "Stormwind" }, typed = mob.typed }
CutOf(mob)
local textMisses = K.misses["a line's text"] or 0
Check("an objective counted up: worked out again", Hits(function() got = CutOf(counted) end) == 0)
Check("  (still 3,4)", got == "3,4", got)
Check("  (its miss told: a line's text, line 4)", (K.misses["a line's text"] or 0) == textMisses + 1
	and K.textAt == 4, K.textAt)
-- the quest log changed
CutOf(mob)
wow.Fire("QUEST_LOG_UPDATE")
Check("the quest log changed: worked out again", Hits(function() CutOf(mob) end) == 0)
-- the same lines, another unit (another GUID)
CutOf(mob)
T.units.mob2 = { enemy = true, kind = "Humanoid" }
local other = { unit = "mob2", texts = mob.texts, typed = mob.typed }
Check("the same lines on another mob: worked out again", Hits(function() CutOf(other) end) == 0)
-- the same mob turned friendly: its level is Level's now, not LevelEnemy's
T.AllShown()
db.tooltipShowLevelFirst = false
local lvl = { unit = "mob", texts = { "Defias Bandit", "Level 12 Humanoid", "Stormwind" } }
Check("an enemy's level: LevelEnemy's, kept (Level out: stays)", CutOf(lvl) == "", CutOf(lvl))
T.units.mob.enemy = false
Check("turned friendly: worked out again", Hits(function() got = CutOf(lvl) end) == 0)
Check("  (Level out: its level goes)", got == "2", got)
T.units.mob.enemy = true
-- a secret line: not kept
local secret = {}
local isSecretWas = issecretvalue
issecretvalue = function(v) return v == secret.text end -- luacheck: ignore 121
secret.text = "Level 12 Humanoid"
CutOf(lvl)
Check("a secret line: never kept", Hits(function() CutOf(lvl) end) == 0)
issecretvalue = isSecretWas -- luacheck: ignore 121
-- an object or an item: never kept
local h = K.hits
CutOf(SHAPES.worldquest) CutOf(SHAPES.worldquest) CutOf(SHAPES.itemhint) CutOf(SHAPES.itemhint)
Check("objects and items: never kept", K.hits == h, K.hits - h)
-- the Questie lines' switch: Questie coming up forgets them
CutOf(lvl)
local upWas = ns.AddonUp
ns.AddonUp = function(name) return name == "Questie" end
local linesWas = ns.QuestieTooltipLines
ns.QuestieTooltipLines = ns.QuestieTooltipLines or function() return {} end
Check("Questie came up: worked out again", Hits(function() CutOf(lvl) end) == 0)
ns.AddonUp, ns.QuestieTooltipLines = upWas, linesWas
T.AllShown()

print(("%d checks, %s"):format(checks, fails == 0 and "ALL PASS" or (fails .. " FAILED")))
