-- The minimap sweep's quest widths built ahead (UI/NodeSweep.lua: WarmQuestWidths,
-- WarmStep, cursor.QuestWidths; the audit kit's matrix, Tools/offline/matrix.lua; fix
-- card Tools/audits/2026-12-10-quest-warm-gates.md):
--   python -I Tools/offline/run.py Tools/offline/questwarmmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/questwarmmatrix.lua forever --base <ref>
-- Three quests, 8 texts to measure (titles, each with one objective line). A dot asks
-- (3 measured a call), then 5 seconds with no event; or the log changes
-- (QUEST_LOG_UPDATE) and 5 seconds pass. The sweep's settings on (the Minimap page
-- on, Nearby Dots' own tick) or off. Each cell: texts measured in all.
-- What's right: with the sweep on, the list is built whole after a first ask even
-- with no new event (after login it waited for the next quest or group event,
-- 3163c4d6); with it off, nothing is built ahead (after one ask it was, on every
-- quest, group and zone event). Checkup 2026-12-09.
-- luacheck: push ignore 111 112 113 121 122 212 431
local client = arg and arg[1] or "forever"
local QUESTS = {
	{ title = "The Kobold Menace", id = 11, objectives = {
		{ text = "Kobold Laborer slain: 3/12" }, { text = "Kobold Worker slain: 10/10" } } },
	{ title = "Wolves Across the Border", id = 12, objectives = { { text = "Tough Wolf Meat: 0/8" } } },
	{ title = "Stormwind Ho!", id = 13, objectives = {
		{ text = "0/10 Daggerspine Shorehunter slain" }, { text = "0/10 Daggerspine Siren slain" } } },
}
local now, timers = 1000, {}
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	C_Timer.After = function(s, fn) timers[#timers + 1] = { at = now + s, fn = fn } end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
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
ns.DotNameSize("x") -- (makes the measure tooltip)
local tip = _G.CinematicDotNameMeasure
local measures = 0
tip.SetText = function(self, text) self.cineShown, measures = text, measures + 1 end
tip.GetWidth = function(self) return #(self.cineShown or "") * 5 end
local function Pump(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.05
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		for _, t in ipairs(due) do t.fn() end
	end
end
-- (Before any ask: nothing built on the log's events, either way.)
measures = 0
wow.Fire("QUEST_LOG_UPDATE")
Pump(5)
print((measures == 0 and "PASS " or "FAIL ") .. "no dot asked yet, the sweep's settings off: nothing built on an event (" .. measures .. ")")
-- (The sweep's settings on, no dot asked yet: built at login where this client
-- sweeps with the cursor, so the first dot after a login finds it whole. Run
-- q48af 2026-12-11: "quest widths in use 0" then, a quest's arrow heard as a
-- dot that brought the minimap up. Elsewhere still nothing.)
do
	local saved = { db.handleFrames, db.showInMinimap, db.handleMinimap, db.minimapNodesByCursor }
	db.handleFrames, db.showInMinimap, db.handleMinimap, db.minimapNodesByCursor = true, true, true, true
	-- (Whether this client sweeps with the cursor, both ways: the stub has no
	-- Forever minimap, so it's said here.)
	local can = ns.CanCursorSweepMinimap
	for round, cursorSweep in ipairs({ false, true }) do
		ns.CanCursorSweepMinimap = function() return cursorSweep end
		for i, quest in ipairs(QUESTS) do quest.title = ("Login %d quest %d"):format(round, i) end
		ns.DotQuestReset()
		measures = 0
		-- (The log's first update at login: PLAYER_ENTERING_WORLD here would run
		-- every other file's login, not this stub's to carry.)
		wow.Fire("QUEST_LOG_UPDATE")
		Pump(5)
		local built = measures
		local want = cursorSweep and 8 or 0
		print((built == want and "PASS " or "FAIL ")
			.. ("login, no dot asked, settings on, cursor sweep %s: %d measured (want %d)"):format(
				tostring(cursorSweep), built, want))
	end
	ns.CanCursorSweepMinimap = can
	db.handleFrames, db.showInMinimap, db.handleMinimap, db.minimapNodesByCursor = saved[1], saved[2], saved[3], saved[4]
end
local round = 0
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "quest-warm-gates",
	fixed = { client = client },
	dims = {
		{ "sweep", { "on", "off" } },
		{ "then", { "ask", "event" } },
	},
	cell = function(c)
		round = round + 1
		-- (New titles each cell: a text measured once is kept, not measured again.)
		for i, quest in ipairs(QUESTS) do quest.title = ("Quest %d of round %d"):format(i, round) end
		-- (On: UI Manager, its Minimap page and Nearby Dots' tick, as a player whose
		-- sweep runs; a new install has UI Manager off. Off: the tick off.)
		db.handleFrames, db.showInMinimap, db.handleMinimap = true, true, true
		db.minimapNodesByCursor = c.sweep == "on"
		Pump(5) -- (anything left from the cell before)
		ns.DotQuestReset()
		measures = 0
		if c["then"] == "ask" then
			ns.DotQuestWidthsNow()
		else
			wow.Fire("QUEST_LOG_UPDATE")
		end
		Pump(5)
		return measures .. " measured"
	end,
	pins = {
		{ "sweep=on", "8 measured" },
		{ "sweep=off then=ask", "3 measured" },
		{ "sweep=off then=event", "0 measured" },
	},
})
-- luacheck: pop
