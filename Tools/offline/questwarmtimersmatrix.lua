-- The minimap sweep's quest widths built ahead: one timer at a time (UI/NodeSweep.lua:
-- WarmStep, WarmQuestWidths, cursor.QuestWidths; the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-10-quest-warm-timers.md):
--   python -I Tools/offline/run.py Tools/offline/questwarmtimersmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/questwarmtimersmatrix.lua forever --base <ref>
-- A quest log of few texts (8: built in 3 steps) or many (60: 20 steps), the sweep on.
-- A dot asks, or the log changes (QUEST_LOG_UPDATE); 10 seconds pass. Each cell: texts
-- measured, the most build-ahead timers (the sweep's own) waiting at once, and how many still wait at
-- the end. What's right: the whole list measured once, never more than one timer
-- waiting, none left. Checkup 2026-12-10: WarmStep cleared its pending mark before
-- asking, so each step's ask (the list not whole yet) queued a 1 s timer beside the
-- next frame's: one more chain a step, running the rest all at once.
-- luacheck: push ignore 111 112 113 121 122 212 431
local client = arg and arg[1] or "forever"
local QUESTS = {}
local now, timers = 1000, {}
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	C_Timer.After = function(s, fn)
		local src = debug.getinfo(fn, "S").short_src or ""
		timers[#timers + 1] = { at = now + s, fn = fn, sweep = src:find("NodeSweep.lua", 1, true) ~= nil }
	end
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
local most = 0
local function Pump(seconds)
	local stop = now + seconds
	while now < stop do
		now = now + 0.05
		local due = {}
		for i = #timers, 1, -1 do
			if timers[i].at <= now then due[#due + 1] = table.remove(timers, i) end
		end
		for _, t in ipairs(due) do t.fn() end
		-- (The sweep's own only: other parts' timers on the same events aren't its.)
		local waiting = 0
		for _, t in ipairs(timers) do if t.sweep then waiting = waiting + 1 end end
		if waiting > most then most = waiting end
	end
end
local round = 0
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "quest-warm-timers",
	fixed = { client = client },
	dims = {
		{ "log", { "few", "many" } },
		{ "then", { "ask", "event" } },
	},
	cell = function(c)
		round = round + 1
		-- (New titles each cell: a text measured once is kept, not measured again.
		-- few: 4 quests, a title and an objective each = 8; many: 30 = 60.)
		for i = #QUESTS, 1, -1 do QUESTS[i] = nil end
		for i = 1, c.log == "few" and 4 or 30 do
			QUESTS[i] = { title = ("Quest %d of round %d"):format(i, round), id = 100 + i,
				objectives = { { text = ("Thing %d slain: 0/%d"):format(i, i + 4) } } }
		end
		db.handleFrames, db.showInMinimap, db.handleMinimap = true, true, true
		db.minimapNodesByCursor = true
		Pump(10) -- (anything left from the cell before)
		ns.DotQuestReset()
		measures, most = 0, 0
		if c["then"] == "ask" then
			ns.DotQuestWidthsNow()
		else
			wow.Fire("QUEST_LOG_UPDATE")
		end
		Pump(10)
		local left = 0
		for _, t in ipairs(timers) do if t.sweep then left = left + 1 end end
		return ("%d measured, at most %d waiting, %d left"):format(measures, most, left)
	end,
	pins = {
		{ "log=few", "8 measured, at most 1 waiting, 0 left" },
		{ "log=many", "60 measured, at most 1 waiting, 0 left" },
	},
})
-- luacheck: pop
