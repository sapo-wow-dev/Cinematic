-- /cine debug tooltipnowait: the Tooltips page's No wait for list (Quest
-- objective mobs) in a fight on WoW Forever, where the tooltip's own unit
-- reads secret (ledger Tools/tests/tooltip-no-wait.md). What to do: put the
-- mouse on a mob you need for a quest, then attack it and move the mouse off
-- it and back on during the fight. Steps:
--   1 before   out of a fight, the mouse on a quest mob: every way to tell
--              which unit the tooltip is about read once (probe lines), the
--              No wait answer and its route (PASS/FAIL: a quest mob skips)
--   2 fight    in the fight, the tooltip filled again (mouse off and back
--              on): the same reads; the answer and route now, against what
--              the old code gave (only the tooltip's own unit); the wait
--              state over 3 seconds and how often the tooltip was filled
--              again; a screenshot of the tooltip (PASS/FAIL)
--   3 cine     the fight check with CineMode on, every fill traced
-- Into CinematicDB.tooltipNoWaitTestLog. Dev copy only.
-- (/cine debug tooltipcut, the line cut's own test, is at the end of this file.)
local _, ns = ...

local function Secret(value) return issecretvalue ~= nil and issecretvalue(value) end

-- The plate token that is the mouseover unit, or nil.
local function PlateOfMouseover()
	local ok, plates = pcall(C_NamePlate.GetNamePlates)
	for _, plate in ipairs(ok and type(plates) == "table" and plates or {}) do
		local token = plate.namePlateUnitToken or (plate.UnitFrame and plate.UnitFrame.unit)
		local okSame, same = pcall(UnitIsUnit, "mouseover", token)
		if type(token) == "string" and okSame and not Secret(same) and same then return token end
	end
	return nil
end

-- Each plate's token (both fields) and UnitIsUnit with the mouseover, one line.
local function PlateTokens(r)
	local ok, plates = pcall(C_NamePlate.GetNamePlates)
	local parts = {}
	for i, plate in ipairs(ok and type(plates) == "table" and plates or {}) do
		local field, frameUnit = plate.namePlateUnitToken, plate.UnitFrame and plate.UnitFrame.unit
		local token = field or frameUnit
		local okSame, same = pcall(UnitIsUnit, "mouseover", token)
		parts[#parts + 1] = ("%d field=%s frame=%s same=%s"):format(i, tostring(field), tostring(frameUnit),
			okSame and (Secret(same) and "SECRET" or tostring(same)) or "error")
		if i >= 8 then break end
	end
	r:Log("plates: " .. (#parts > 0 and table.concat(parts, " | ") or "none"))
end

-- Every read the No wait list could go by, one probe line each.
local function ReadAll(r)
	r:Probe("GameTooltip:GetUnit()", function() return GameTooltip:GetUnit() end)
	r:Fields("tooltip data", {
		type = function() local d = GameTooltip:GetTooltipData() return d and d.type end,
		guid = function() local d = GameTooltip:GetTooltipData() return d and d.guid end,
		owner = function() local o = GameTooltip:GetOwner() return o and (o:GetName() or "unnamed") end,
		ownerUnit = function() local o = GameTooltip:GetOwner() return o and o.unit end,
		line1 = function() return GameTooltipTextLeft1:GetText() end,
		lines = function() return GameTooltip:NumLines() end,
	})
	r:Fields("mouseover", {
		exists = function() return UnitExists("mouseover") end,
		guid = function() return UnitGUID("mouseover") end,
		name = function() return UnitName("mouseover") end,
		dead = function() return UnitIsDead("mouseover") end,
		attack = function() return UnitCanAttack("player", "mouseover") end,
		isTarget = function() return UnitIsUnit("mouseover", "target") end,
		related = function() return C_QuestLog.UnitIsRelatedToActiveQuest("mouseover") end,
	})
	local plate = PlateOfMouseover()
	r:Log("mouseover's plate token: " .. tostring(plate))
	PlateTokens(r)
	-- (The tooltip's own token against the mouseover: a plate's, as hovered.)
	pcall(function()
		local _, unit = GameTooltip:GetUnit()
		if type(unit) == "string" and not Secret(unit) then
			r:Probe("UnitIsUnit(mouseover, " .. unit .. ")", UnitIsUnit, "mouseover", unit)
		end
	end)
	-- The unit's tooltip lines as the quest check reads them (C_TooltipInfo).
	pcall(function()
		local data = C_TooltipInfo.GetUnit("mouseover")
		local lines = data and data.lines
		if Secret(lines) or type(lines) ~= "table" then
			r:Log("C_TooltipInfo.GetUnit(mouseover) lines: " .. (Secret(lines) and "SECRET" or type(lines)))
			return
		end
		for i, line in ipairs(lines) do
			r:Fields("info line " .. i, {
				type = function() return line.type end,
				text = function() return line.leftText end,
				completed = function() return line.completed end,
			})
		end
	end)
	r:Probe("ns.IsQuestMob(mouseover)", ns.IsQuestMob, "mouseover")
	r:Probe("ns.IsQuestMob(target)", ns.IsQuestMob, "target")
	if plate then r:Probe("ns.IsQuestMob(" .. plate .. ")", ns.IsQuestMob, plate) end
	if ns.QuestieObjectiveMob and ns.AddonUp("Questie") then
		r:Probe("ns.QuestieObjectiveMob(mouseover)", ns.QuestieObjectiveMob, "mouseover")
	end
	if ns.DescribeQuestMob then r:Probe("ns.DescribeQuestMob(mouseover)", ns.DescribeQuestMob, "mouseover") end
end

-- The game's last No wait answer (as the tooltip was filled), then asked now.
local function Answer(r, label)
	local last = ns.tooltipNoWaitLast
	r:Log(("%s, as filled: yes %s | route %s | tried %s | in fight %s | fills within a second %s | %.1f s ago"):format(
		label, tostring(last and last.yes), tostring(last and last.route), tostring(last and last.tried),
		tostring(last and last.fight), tostring(last and last.calls), last and GetTime() - last.at or -1))
	local okNow, now = r:Probe("SkipsWait(GameTooltip) now", ns.TooltipSkipsWait, GameTooltip)
	return last, okNow and now
end

-- The mouse on an enemy with its tooltip up.
local function Hovering()
	local okE, exists = pcall(UnitExists, "mouseover")
	local okA, attack = pcall(UnitCanAttack, "player", "mouseover")
	return okE and okA and not Secret(exists) and exists and not Secret(attack) and attack
		and GameTooltip:IsShown()
end

-- The fight check (steps fight and cine): waits for the tooltip filled in a
-- fight with the mouse on an enemy, reads everything, then watches 3 s.
local function FightCheck(r)
	r:Set("handleTooltips", true)
	r:Set("tooltipNoWaitQuest", true)
	if (ns.db.tooltipFullAfter or 0) <= 0 then r:Set("tooltipFullAfter", 2) end
	-- (UPDATE_MOUSEOVER_UNIT fires on a unit only, never on leaving one: run 1
	-- waited forever on "moved off". 4 s hovered in the fight with no fill
	-- wakes it too: the fill hook didn't run.)
	local fightAt, hoverSince
	local woke = r:WaitFor("Attack a quest mob and keep the mouse on it", { check = function()
		if not InCombatLockdown() then
			fightAt, hoverSince = nil, nil
			return false
		end
		fightAt = fightAt or GetTime()
		if not Hovering() then
			hoverSince = nil
			return false
		end
		hoverSince = hoverSince or GetTime()
		local last = ns.tooltipNoWaitLast
		if last and last.fight and last.at >= fightAt then return "filled in the fight" end
		return GetTime() - hoverSince >= 4 and "hovered 4 s in the fight, no fill"
	end })
	if woke ~= "filled in the fight" then
		r:Log("no No wait answer made in the fight: the unit fill hook didn't run while hovered")
	end
	ReadAll(r)
	local last = Answer(r, "in the fight")
	r:Log(("old code (the tooltip's own unit only) would skip: %s | new: %s by %s"):format(
		tostring(last and last.route == "tooltip"), tostring(last and last.yes), tostring(last and last.route)))
	r:Verdict(last and last.fight and last.yes, "in the fight the quest mob's tooltip skipped the wait (route "
		.. tostring(last and last.route) .. ", tried " .. tostring(last and last.tried) .. ")")
	local held = true
	for i = 1, 6 do
		r:Sleep(0.5)
		local okS, look, noWait, counting = pcall(ns.TooltipWaitState)
		local shown = GameTooltip:IsShown()
		if shown and not (okS and look) then held = false end
		r:Log(("+%.1fs: After look %s | no wait %s | countdown %s | shown %s | fills within a second %s"):format(
			i * 0.5, tostring(okS and look), tostring(noWait), tostring(counting), tostring(shown),
			tostring(ns.tooltipNoWaitLast and ns.tooltipNoWaitLast.calls)))
		if i == 2 then r:Shot("the quest mob's tooltip in the fight", { behind = GameTooltip }) end
	end
	r:Verdict(held, "while shown, the tooltip kept the After look for 3 s: " .. tostring(held))
end

ns.TestKit.Define({
	name = "tooltipnowait",
	key = "tooltipNoWaitTest",
	title = "Tooltips: No wait for quest mobs in a fight",
	about = "the No wait for list (Quest objective mobs) out of and in a fight",
	needs = "A mob you need for a quest nearby",
	settings = { "handleTooltips", "tooltipNoWaitQuest", "tooltipFullAfter" },
	cineMode = true, -- (step cine wants it on; the fight steps don't care)
	gamepad = false, -- (every step hovers with the mouse)
	putBack = function(extra)
		if extra and extra.cineTurnedOn and ns.IsCineModeOn() then
			pcall(Cinematic_ToggleCineMode)
			return "CineMode off again"
		end
		return ""
	end,
	context = function()
		return ("questie up %s"):format(tostring(ns.AddonUp and ns.AddonUp("Questie")))
	end,
	steps = {
		{ key = "before", title = "a quest mob hovered, out of a fight",
			proven = "tooltipnowait run 1 (qf8f1): out of a fight yes by the tooltip's unit (nameplate2)",
			run = function(r)
			r:Set("handleTooltips", true)
			r:Set("tooltipNoWaitQuest", true)
			if (ns.db.tooltipFullAfter or 0) <= 0 then r:Set("tooltipFullAfter", 2) end
			r:WaitFor("Put your mouse on a mob you need for a quest (don't attack it yet)",
				{ check = function() return not InCombatLockdown() and Hovering() and "hovered" end })
			r:Sleep(0.3)
			ReadAll(r)
			local last, now = Answer(r, "out of a fight")
			r:Verdict(now == true, "out of a fight the quest mob skips the wait: " .. tostring(now)
				.. " (route " .. tostring(last and last.route) .. "; a FAIL here: not a quest mob, or the check is off)")
		end },
		{ key = "fight", title = "in the fight, hovered again (CineMode off)",
			proven = "tooltipnowait run 2 (q2085): plate-hovered quest mob skipped the wait in a fight, look held 3 s",
			run = function(r) FightCheck(r) end },
		{ key = "cine", title = "in the fight with CineMode on", run = function(r)
			-- (Your report's case: CineMode on. Its tooltip hiding (Effects.lua)
			-- hides and shows the tooltip again: every fill and its trace logged.)
			if not ns.IsCineModeOn() then
				pcall(Cinematic_ToggleCineMode)
				r:Keep("cineTurnedOn", true)
			end
			r:Log("CineMode on: " .. tostring(ns.IsCineModeOn()))
			ns.tooltipTrace = { started = GetTime() }
			local seen, wasShown
			local watch = C_Timer.NewTicker(0.1, function()
				local last = ns.tooltipNoWaitLast
				local shown = GameTooltip:IsShown() and true or false
				if last ~= seen or shown ~= wasShown then
					seen, wasShown = last, shown
					local okU, _, unit = pcall(GameTooltip.GetUnit, GameTooltip)
					local okS, look, noWait, counting = pcall(ns.TooltipWaitState)
					local okL, line1 = pcall(function() return GameTooltipTextLeft1:GetText() end)
					r:Log(("fill/show: shown %s | unit %s | line1 %s | lines %s | answer %s by %s, tried %s, fight %s"
						.. " | After look %s, no wait %s, countdown %s"):format(tostring(shown),
						okU and (Secret(unit) and "SECRET" or tostring(unit)) or "error",
						okL and (Secret(line1) and "SECRET" or tostring(line1)) or "error",
						tostring(GameTooltip:NumLines()), tostring(last and last.yes), tostring(last and last.route),
						tostring(last and last.tried), tostring(last and last.fight), tostring(okS and look),
						tostring(noWait), tostring(counting)))
				end
			end)
			FightCheck(r)
			watch:Cancel()
			local trace = ns.tooltipTrace
			ns.tooltipTrace = nil
			r:Log("CineMode tooltip trace (Effects.lua): " .. (#trace > 0 and table.concat(trace, " | ") or "none"))
		end },
		{ key = "sweep", title = "mouse swept over quest mobs (same name, corpses)", run = function(r)
			-- (User 2026-12-09: a Lashtail Raptor's tooltip waited, its objective
			-- line showing only after the countdown. No wait was asked once per
			-- name, so a no from the first fill held: a corpse or another mob of
			-- that name just before, or quest lines on a later fill. Now asked
			-- again while waiting when the fill's lines change. FAIL: a tooltip
			-- with a quest objective line not in the After look for 0.3 s.)
			r:Set("handleTooltips", true)
			r:Set("tooltipNoWaitQuest", true)
			if (ns.db.tooltipFullAfter or 0) <= 0 then r:Set("tooltipFullAfter", 2) end
			-- (A fill after the page was switched on: q6dde's first hover was
			-- filled with it still off, so nothing was asked.)
			local setAt = GetTime()
			r:WaitFor("Out of a fight, put your mouse on a mob you need for a quest",
				{ check = function()
					local last = ns.tooltipNoWaitLast
					return not InCombatLockdown() and Hovering() and last and last.at >= setAt and "hovered"
				end })
			r:Log("Now for 15 s: move the mouse from mob to mob of that kind (over a corpse of it too if one's near)")
			ns.TestPrompt("Move the mouse from quest mob to quest mob (and over a corpse of one) for 15 s", 15)
			-- (From the tooltip's data, not its rows: the On first hover look
			-- takes the quest lines out of the rows, as in the user's shot.)
			local function ObjectiveShown()
				local ok, found = pcall(function()
					local data = GameTooltip:GetTooltipData()
					local lines = data and not Secret(data) and data.lines
					for i, line in ipairs(type(lines) == "table" and lines or {}) do
						local text = line.leftText
						if i > 1 and type(text) == "string" and not Secret(text) and text:find("%d+%s*/%s*%d+")
							and not text:find("^%s*%-?%s*(%d+)%s*/%s*%1[^%d]") then -- (done: 10/10)
							return true
						end
					end
					return false
				end)
				return ok and found
			end
			local seen, waitingSince, worst, quests, bad, lastQuestName = nil, nil, 0, 0, {}, nil
			local start = GetTime()
			while GetTime() - start < 15 do
				r:Sleep(0.05)
				local okS, look, noWait, counting = pcall(ns.TooltipWaitState)
				local shown = GameTooltip:IsShown()
				local okL, line1 = pcall(function() return GameTooltipTextLeft1:GetText() end)
				local name = okL and not Secret(line1) and tostring(line1) or "?"
				local quest = shown and ObjectiveShown()
				local last = ns.tooltipNoWaitLast
				local key = tostring(shown) .. name .. tostring(GameTooltip:NumLines()) .. tostring(look)
					.. tostring(last and last.at)
				if key ~= seen then
					seen = key
					r:Log(("+%.2fs fill/show: shown %s | %s | lines %s | objective shown %s | After look %s, no wait %s,"
						.. " countdown %s | answer %s by %s, tried %s"):format(GetTime() - start, tostring(shown), name,
						tostring(GameTooltip:NumLines()), tostring(quest), tostring(okS and look), tostring(noWait),
						tostring(counting), tostring(last and last.yes), tostring(last and last.route),
						tostring(last and last.tried)))
				end
				if quest and not (okS and look) then
					waitingSince = waitingSince or GetTime()
					local long = GetTime() - waitingSince
					if long > worst then worst = long end
					if long > 0.3 and not bad[name] then
						bad[name] = true
						-- (qc7bf: a Thrashtail Basilisk waited, quest check no by
						-- nameplate1, and the line it matched wasn't logged: every
						-- data line, its type and completed, and the quest check's reads.)
						pcall(function()
							local data = GameTooltip:GetTooltipData()
							for i, line in ipairs(data and data.lines or {}) do
								r:Fields("waiting tooltip's data line " .. i, {
									text = function() return line.leftText end,
									type = function() return line.type end,
									completed = function() return line.completed end,
								})
							end
						end)
						ReadAll(r)
						-- (q6dde: a type 8 line, not completed, thrown out as a
						-- done quest's: which quest, and the game's answers for it.)
						r:Probe("ns.DescribeQuestKills(mouseover)", ns.DescribeQuestKills, "mouseover")
						r:Probe("ns.DescribeQuestSpent(mouseover)", ns.DescribeQuestSpent, "mouseover")
						r:Probe("ns.DescribeDoneQuests()", ns.DescribeDoneQuests)
						r:Shot("a quest mob's tooltip still waiting: " .. name, { behind = GameTooltip })
					end
				else
					-- (Counted once per tooltip, not per look: qc7bf said 216.)
					if quest and waitingSince == nil and name ~= lastQuestName then
						quests = quests + 1
						lastQuestName = name
					end
					if not shown then lastQuestName = nil end
					waitingSince = nil
				end
			end
			local names = {}
			for name in pairs(bad) do names[#names + 1] = name end
			r:Log(("quest tooltips seen in the After look: %d | longest wait with an objective line: %.2f s"):format(
				quests, worst))
			r:Verdict(quests > 0, "a quest mob's tooltip was hovered (" .. quests .. " seen)")
			r:Verdict(#names == 0, "no tooltip with a quest objective line waited over 0.3 s"
				.. (#names > 0 and (": " .. table.concat(names, ", ")) or ""))
		end },
	},
})

-- /cine debug tooltipcut: the Tooltips page's line cut (the lines it takes
-- out of a tooltip), Dev copy only. In this file (not a new one) so a /reload
-- loads it: a new TOC line needs the game restarted. Steps:
--   cutkb      out of a fight, the mouse kept on any unit: the game's refill
--              10 times with the old cut (ns.perfOld.tooltipCut) and 10 with
--              the new (garbage, ms, rows shown), then the cut alone 20 times
--              each (PASS/FAIL: same unit throughout, same rows, the cut under
--              4 KB and under half the old). /perf 2026-12-04, ledger row 41.
--   kept       out of a fight, the mouse kept on a mob you need for a quest:
--              the same, each line's part worked out every time
--              (ns.perfOld.tooltipPartsKept) and kept for the unit (PASS/FAIL:
--              same rows, kept parts used on every refill, the cut alone
--              faster and no more garbage). Ledger row 43.
--   labels    out of a fight, the mouse kept on a mob you need for a quest,
--              then one other unit: each data line's label and text, the rows
--              shown, then the game's refill with its quest and threat lines
--              skipped by a line pre-call (TooltipDataProcessor.AddLinePreCall)
--              and again with nothing skipped (a design probe: skip lines
--              before they're added? PASS/FAIL: lines skipped, each gone with
--              no blank row, all back after). Its line hooks stay till /reload
--              (the game can't take one out); a /reload after the test drops them.
-- Into CinematicDB.tooltipCutTestLog.

-- The tooltip's rows, one entry each { text, shown } (text "SECRET",
-- "error" or nil), and how many are blank (nil, "" or spaces). Kept apart, not
-- joined: a quest objective's "4/15" broke the joined rows' split (audit
-- 2026-12-04). Offline: Tools/offline/tooltipcutrows.lua.
local function TipRows(tooltip)
	local rows = {}
	local okN, count = pcall(tooltip.NumLines, tooltip)
	for i = 1, okN and type(count) == "number" and count or 0 do
		local left = _G["GameTooltipTextLeft" .. i]
		local text, shown = "error", false
		if left then
			local okT, t = pcall(left.GetText, left)
			text = not okT and "error" or Secret(t) and "SECRET" or t
			local okS, s = pcall(left.IsShown, left)
			shown = okS and s and true or false
		end
		rows[#rows + 1] = { text = text, shown = shown }
	end
	return rows
end
local function Blanks(rows)
	local blanks = 0
	for _, row in ipairs(rows) do
		local t = row.text
		if row.shown and (t == nil or (type(t) == "string" and not t:find("%S"))) then blanks = blanks + 1 end
	end
	return blanks
end
local function Shown(rows)
	local out = {}
	for _, row in ipairs(rows) do
		if row.shown then out[#out + 1] = row.text == nil and "(blank)" or tostring(row.text) end
	end
	return out
end
local function SameRows(a, b)
	local sa, sb = Shown(a), Shown(b)
	if #sa ~= #sb then return false end
	for i = 1, #sa do
		if sa[i] ~= sb[i] then return false end
	end
	return true
end
local function Joined(rows) return table.concat(Shown(rows), " | ") end
ns.TooltipCutTestRows = { Rows = TipRows, Blanks = Blanks, Same = SameRows, Joined = Joined } -- (offline)

-- The hovered unit's name (line 1), nil when unreadable.
local function TipName()
	local okT, text = pcall(GameTooltipTextLeft1.GetText, GameTooltipTextLeft1)
	return okT and type(text) == "string" and not Secret(text) and text or nil
end
-- The tooltip up out of a fight about a readable unit: its name, else nil.
local function HoveredName()
	if InCombatLockdown() or not GameTooltip:IsShown() then return nil end
	local okU, _, unit = pcall(GameTooltip.GetUnit, GameTooltip)
	if not (okU and type(unit) == "string" and not Secret(unit)) then return nil end
	return TipName()
end
-- Still the same unit's tooltip, up.
local function Still(name)
	return name ~= nil and HoveredName() == name
end

-- The game's refill, n times, measured (garbage collection always back on,
-- even on an error). Returns KB and ms a refill, how many ran, and whether
-- the tooltip stayed on name's unit throughout.
local function MeasureRefills(name, n)
	collectgarbage("collect")
	collectgarbage("stop")
	local kb, at, done, same = collectgarbage("count"), debugprofilestop(), 0, true
	pcall(function()
		for _ = 1, n do
			if not Still(name) then same = false break end
			GameTooltip:RefreshData()
			done = done + 1
		end
	end)
	local ms = debugprofilestop() - at
	kb = collectgarbage("count") - kb
	collectgarbage("restart")
	if not Still(name) then same = false end
	return done > 0 and kb / done or -1, done > 0 and ms / done or -1, done, same
end
-- The game's quest title and objective lines (by their data label) and how
-- many of those texts are among the rows shown.
local function QuestRowsShown(rows)
	local kinds = Enum and Enum.TooltipDataLineType
	local okD, data = pcall(GameTooltip.GetTooltipData, GameTooltip)
	local labeled, shown, texts = 0, 0, {}
	if kinds and okD and type(data) == "table" and type(data.lines) == "table" then
		for _, line in ipairs(data.lines) do
			local text = line.leftText
			if (line.type == kinds.QuestTitle or line.type == kinds.QuestObjective) and type(text) == "string"
				and not Secret(text) then
				labeled = labeled + 1
				texts[text] = true
			end
		end
	end
	for _, row in ipairs(rows) do
		if row.shown and texts[row.text] then shown = shown + 1 end
	end
	return { labeled = labeled, shown = shown }
end

-- The cut alone, n times on the tooltip as it is: KB and ms a call.
local function MeasureCut(n)
	local _, unit = GameTooltip:GetUnit()
	if not (type(unit) == "string" and not Secret(unit) and ns.TooltipLinesToCut) then return -1, -1 end
	collectgarbage("collect")
	collectgarbage("stop")
	local before, at, done = collectgarbage("count"), debugprofilestop(), 0
	pcall(function()
		for _ = 1, n do
			ns.TooltipLinesToCut(GameTooltip, GameTooltip:NumLines(), unit)
			done = done + 1
		end
	end)
	local ms = debugprofilestop() - at
	local kb = collectgarbage("count") - before
	collectgarbage("restart")
	return done > 0 and kb / done or -1, done > 0 and ms / done or -1
end

-- The labels step's line hooks: added once a session, only for the labels it
-- skips (the game can't take one out; while any is in, every tooltip line goes
-- through the game's addon path: a table a line). Skip only while probe.on,
-- which is set right around one pcall'd refill and cleared in putBack too.
local SKIP_LABELS = { "QuestTitle", "QuestObjective", "QuestPlayer", "UnitThreat" }
local function LabelProbe()
	ns.tooltipLabelProbe = ns.tooltipLabelProbe or { on = false }
	local probe = ns.tooltipLabelProbe
	local kinds = Enum and Enum.TooltipDataLineType
	if probe.added or not (kinds and TooltipDataProcessor and TooltipDataProcessor.AddLinePreCall) then
		return probe
	end
	probe.added = {}
	for _, label in ipairs(SKIP_LABELS) do
		if kinds[label] then
			probe.added[#probe.added + 1] = label
			TooltipDataProcessor.AddLinePreCall(kinds[label], function(tooltip)
				if not probe.on or tooltip ~= GameTooltip then return nil end
				probe.skipped = (probe.skipped or 0) + 1
				return true
			end)
		end
	end
	return probe
end
-- One refill with the hooked labels skipped: lines skipped, and whether it ran.
local function RefillSkipping(probe)
	probe.skipped, probe.on = 0, true
	local ok = pcall(GameTooltip.RefreshData, GameTooltip)
	probe.on = false
	return probe.skipped or 0, ok
end

ns.TestKit.Define({
	name = "tooltipcut",
	key = "tooltipCutTest",
	title = "Tooltips: line cut",
	about = "the lines the Tooltips page takes out: their garbage, and the game's line labels",
	needs = "Out of a fight, a mob you need for a quest nearby",
	settings = { "handleTooltips", "tooltipFullAfter", "tooltipShowLevelFirst", "tooltipShowLevelEnemyFirst",
		"tooltipShowLevelPlayerFirst", "tooltipShowQuestFirst", "tooltipShowLevelLater", "tooltipShowLevelEnemyLater",
		"tooltipShowLevelPlayerLater", "tooltipShowQuestLater" },
	cineMode = false, -- (CineMode hides a tooltip when the mouse rests: it would cut the refills short)
	gamepad = false, -- (every step hovers with the mouse)
	putBack = function()
		if ns.perfOld then ns.perfOld.tooltipCut, ns.perfOld.tooltipPartsKept = nil, nil end
		if ns.tooltipLabelProbe then ns.tooltipLabelProbe.on = false end
		return ""
	end,
	steps = {
		{ key = "cutkb", title = "a hovered tooltip refilled: garbage and rows, old cut and new",
			proven = "q2966 (tooltipnowait cutkb): cut alone 89.03 -> 0.22 KB, refill 105.2 -> 16.0 KB, same lines",
			run = function(r)
			r:Set("handleTooltips", true)
			r:Set("tooltipFullAfter", 30) -- (the First column all through: the cut runs on every refill)
			r:Set("tooltipShowLevelFirst", false)
			r:Set("tooltipShowLevelEnemyFirst", false)
			local name = r:WaitFor("Put your mouse on any mob or NPC (out of a fight) and KEEP it there till "
				.. "this box moves on", { check = HoveredName })
			local okN, entries = pcall(C_QuestLog.GetNumQuestLogEntries)
			r:Log(("hovered %s | quest log entries (headers too): %s"):format(tostring(name),
				tostring(okN and entries)))
			local function Pass(old)
				ns.perfOld = ns.perfOld or {}
				ns.perfOld.tooltipCut = old or nil
				pcall(GameTooltip.RefreshData, GameTooltip)
				local rows = TipRows(GameTooltip)
				local kb, ms, done, same = MeasureRefills(name, 10)
				local cut = MeasureCut(20)
				ns.perfOld.tooltipCut = nil
				return { kb = kb, ms = ms, done = done, same = same, rows = rows, cut = cut }
			end
			local old, new = Pass(true), Pass(false)
			for label, p in pairs({ old = old, new = new }) do
				r:Log(("%s: %.2f KB and %.3f ms a refill (%d of 10, same unit %s), the cut alone %.2f KB | rows: %s")
					:format(label, p.kb, p.ms, p.done, tostring(p.same), p.cut, Joined(p.rows)))
			end
			r:Verdict(old.same and new.same and old.done == 10 and new.done == 10,
				("the same unit's tooltip up for every refill: old %d, new %d of 10"):format(old.done, new.done))
			r:Verdict(SameRows(old.rows, new.rows), "the same rows shown, old cut and new")
			r:Verdict(new.cut >= 0 and new.cut < 4 and new.cut * 2 < old.cut,
				("the cut alone: %.2f -> %.2f KB a call"):format(old.cut, new.cut))
			r:Shot("the hovered tooltip after the new cut's refills", { behind = GameTooltip })
		end },
		{ key = "kept", title = "a hovered tooltip refilled: each line's part kept for the unit, or worked out again",
			proven = "qc9a2: kept parts used 10 of 10 refills, same rows, quest lines cut; the cut alone "
				.. "0.050 -> 0.030 ms, 0.27 -> 0.28 KB",
			run = function(r)
			-- (UI/TooltipParts.lua's kept parts, 2026-12-04; ns.perfOld.tooltipPartsKept
			-- works every line out on every cut, as before. Offline:
			-- Tools/offline/tooltipcutgarbage.lua, 0.041 -> 0.013 ms, 2.66 -> 0.14 KB.)
			r:Set("handleTooltips", true)
			r:Set("tooltipFullAfter", 30) -- (the First column all through: the cut runs on every refill)
			r:Set("tooltipShowLevelFirst", false)
			r:Set("tooltipShowLevelEnemyFirst", false)
			r:Set("tooltipShowQuestFirst", false)
			-- (A mob you need for a quest skips the wait: its After column from
			-- the start. Its parts out there too, or nothing is cut: qfc9a ran no
			-- cut at all on its refills.)
			r:Set("tooltipShowLevelLater", false)
			r:Set("tooltipShowLevelEnemyLater", false)
			r:Set("tooltipShowQuestLater", false)
			local K = ns.TooltipKeptParts
			if type(K) ~= "table" then
				r:Verdict(false, "the kept parts are there (ns.TooltipKeptParts)")
				return
			end
			-- (Only a mob whose tooltip has quest lines: the quest check needs one.)
			local NO_ROWS = {}
			local name = r:WaitFor("Put your mouse on a mob you need for a quest (out of a fight) and KEEP it "
				.. "there till this box moves on", { check = function()
					local hovered = HoveredName()
					return hovered and QuestRowsShown(NO_ROWS).labeled > 0 and hovered
				end })
			r:Log(("hovered %s | questie up: %s"):format(tostring(name),
				tostring(ns.AddonUp and ns.AddonUp("Questie"))))
			local function Pass(old)
				ns.perfOld = ns.perfOld or {}
				ns.perfOld.tooltipPartsKept = old or nil
				pcall(GameTooltip.RefreshData, GameTooltip)
				local rows = TipRows(GameTooltip)
				local quest = QuestRowsShown(rows)
				local hits, cuts, missed = K.hits, K.cuts, {}
				for why, n in pairs(K.misses) do missed[why] = n end
				local kb, ms, done, same = MeasureRefills(name, 10)
				local refillHits, refillCuts = K.hits - hits, K.cuts - cuts
				local why = {}
				for reason, n in pairs(K.misses) do
					if n > (missed[reason] or 0) then why[#why + 1] = ("%s %d"):format(reason, n - (missed[reason] or 0)) end
				end
				local textAt = K.textAt
				local cutKB, cutMs = MeasureCut(20)
				ns.perfOld.tooltipPartsKept = nil
				return { kb = kb, ms = ms, done = done, same = same, rows = rows, hits = refillHits, quest = quest,
					cutKB = cutKB, cutMs = cutMs, cuts = refillCuts, why = table.concat(why, ", "),
					textAt = textAt, keptText = Secret(K.texts[textAt]) and "SECRET" or tostring(K.texts[textAt]) }
			end
			local old, new = Pass(true), Pass(false)
			for _, label in ipairs({ "old", "new" }) do
				local p = label == "old" and old or new
				r:Log(("%s: %.2f KB and %.3f ms a refill (%d of 10, same unit %s, kept parts used %d), the cut alone "
					.. "%.2f KB and %.4f ms | rows: %s"):format(label, p.kb, p.ms, p.done, tostring(p.same), p.hits,
					p.cutKB, p.cutMs, Joined(p.rows)))
				r:Log(("  %s refills: cuts run %d, kept parts not used: %s | a line's text first "
					.. "differed at line %d, kept as %q"):format(label, p.cuts, p.why ~= "" and p.why or "never",
					p.textAt, p.keptText))
			end
			r:Verdict(old.same and new.same and old.done == 10 and new.done == 10,
				("the same unit's tooltip up for every refill: old %d, new %d of 10"):format(old.done, new.done))
			r:Verdict(SameRows(old.rows, new.rows), "the same rows shown, worked out and kept")
			r:Verdict(old.cuts >= old.done and new.cuts >= new.done and old.done > 0,
				("a cut ran on every refill: old %d, new %d cuts"):format(old.cuts, new.cuts))
			r:Verdict(new.quest.labeled > 0 and new.quest.shown == 0 and old.quest.shown == 0,
				("the quest lines cut from the rows shown: %d labeled, shown old %d, new %d"):format(
				new.quest.labeled, old.quest.shown, new.quest.shown))
			r:Verdict(old.hits == 0 and new.hits >= new.done,
				("kept parts used on each refill: old %d, new %d of %d"):format(old.hits, new.hits, new.done))
			r:Verdict(new.cutMs >= 0 and new.cutMs < old.cutMs,
				("the cut alone: %.4f -> %.4f ms a call"):format(old.cutMs, new.cutMs))
			-- (No more garbage, give or take a cut table: qc9a2 0.27 -> 0.28 KB
			-- was noise, the KB counter's own step.)
			r:Verdict(new.cutKB >= 0 and new.cutKB <= old.cutKB + 0.05,
				("the cut alone no more garbage (0.05 KB leeway): %.2f -> %.2f KB a call"):format(old.cutKB, new.cutKB))
		end },
		{ key = "levelsplit", title = "a friendly player's level and a friendly NPC's: each row on its own",
			run = function(r)
			-- (Level (friendly players) and Level (friendly NPCs), 2026-12-16;
			-- offline: Tools/offline/tooltipcutmatrix.lua, tooltiplevelplayer.lua.
			-- Yourself is the friendly player, set on the tooltip with no hover; the
			-- NPC is the one hover.)
			r:Set("handleTooltips", true)
			r:Set("tooltipFullAfter", 30) -- (the First column all through)
			local word = LEVEL or "Level"
			local function LevelShown(rows)
				for _, row in ipairs(rows) do
					if row.shown and type(row.text) == "string" and row.text:find(word, 1, true) then
						return row.text
					end
				end
				return nil
			end
			local function Rows(setter)
				r:Set("tooltipShowLevelPlayerFirst", setter.player)
				r:Set("tooltipShowLevelFirst", setter.npc)
				setter.show()
				r:Sleep(0.4)
				return TipRows(GameTooltip)
			end
			local function Self()
				GameTooltip:SetOwner(UIParent, "ANCHOR_CURSOR")
				GameTooltip:SetUnit("player")
			end
			local on = LevelShown(Rows({ player = true, npc = false, show = Self }))
			r:Verdict(on ~= nil, "yourself: Level (friendly players) on, Level (friendly NPCs) off: your level shows (" .. tostring(on) .. ")")
			local off = LevelShown(Rows({ player = false, npc = true, show = Self }))
			r:Verdict(off == nil, "yourself: Level (friendly players) off, Level (friendly NPCs) on: your level is gone (" .. tostring(off) .. ")")
			r:Shot("yourself, the players' Level row off", { behind = GameTooltip })
			local name = r:WaitFor("Put your mouse on a friendly NPC (a vendor, a trainer, a guard), out of a fight, "
				.. "and KEEP it there till this box moves on", { check = function()
					local hovered = HoveredName()
					if not hovered or not UnitExists("mouseover") then return nil end
					local okA, attack = pcall(UnitCanAttack, "player", "mouseover")
					local okP, player = pcall(UnitIsPlayer, "mouseover")
					if okA and okP and attack == false and player == false then return hovered end
				end })
			r:Log("hovered " .. tostring(name))
			local function Refresh() pcall(GameTooltip.RefreshData, GameTooltip) end
			local npcOn = LevelShown(Rows({ player = false, npc = true, show = Refresh }))
			r:Verdict(npcOn ~= nil, "the NPC: Level (friendly NPCs) on, players' off: its level shows (" .. tostring(npcOn) .. ")")
			local npcOff = LevelShown(Rows({ player = true, npc = false, show = Refresh }))
			r:Verdict(npcOff == nil, "the NPC: Level (friendly NPCs) off, players' on: its level is gone (" .. tostring(npcOff) .. ")")
			r:Shot("the NPC, its Level row off", { behind = GameTooltip })
		end },
		{ key = "labels", title = "the game's line labels, and quest lines skipped before they're added",
			proven = "q8826: 4 quest lines skipped on Defias Trapper, each gone, no blank row, all back after; "
				.. "only name and quest lines labeled",
			run = function(r)
			-- Design probe (2026-12-04): could the Tooltips page skip lines in
			-- the game's line pre-call instead of cutting and moving them after?
			-- Runs q6cb0/q013c: Forever labels only the name and quest lines
			-- (level, type, corpse, guild, class, faction, PvP: None). Our own
			-- cut is off throughout (tooltipFullAfter 0): the rows are the game's.
			r:Set("handleTooltips", true)
			r:Set("tooltipFullAfter", 0)
			local kinds = Enum and Enum.TooltipDataLineType
			local probe = LabelProbe()
			r:Log(("line hooks: %s | questie up: %s"):format(
				probe.added and table.concat(probe.added, ", ") or "none (no AddLinePreCall here)",
				tostring(ns.AddonUp and ns.AddonUp("Questie"))))
			if not (probe.added and #probe.added > 0) then
				r:Verdict(false, "the game has no line pre-call for the quest labels here")
				return
			end
			local names = {}
			for label, value in pairs(kinds) do names[value] = label end
			local seen, results, kindsSeen, skippedOnce = {}, {}, {}, false
			local asks = 0
			while asks < 6 and not (skippedOnce and #results >= 2) do
				asks = asks + 1
				local want = skippedOnce and "any other unit (a friendly NPC, a player, your own portrait)"
					or "a mob you need for a quest"
				local woke, label = r:WaitFor(("Put your mouse on %s, out of a fight, and KEEP it there till this "
					.. "box moves on (%d)"):format(want, asks), {
					buttons = { "Done" },
					check = function()
						local name = HoveredName()
						return name and not seen[name] and name
					end })
				if woke == "button" or label == "Done" then break end
				local name = woke
				local _, unit = GameTooltip:GetUnit()
				local okD, data = pcall(GameTooltip.GetTooltipData, GameTooltip)
				local labeled = 0
				if okD and data and not Secret(data) and type(data.lines) == "table" then
					for i, line in ipairs(data.lines) do
						local kind = Secret(line.type) and "SECRET" or names[line.type] or tostring(line.type)
						kindsSeen[kind] = true
						for _, skip in ipairs(probe.added) do
							if kind == skip then labeled = labeled + 1 end
						end
						r:Log(("  %s data %d: %s | %s"):format(name, i, kind,
							Secret(line.leftText) and "SECRET" or tostring(line.leftText)))
					end
				else
					r:Log(("  %s data: %s"):format(name, okD and (Secret(data) and "SECRET" or type(data)) or "error"))
				end
				local before = TipRows(GameTooltip)
				local skipped, okR = RefillSkipping(probe)
				local stillSkip = Still(name)
				local during = TipRows(GameTooltip)
				pcall(GameTooltip.RefreshData, GameTooltip)
				local stillBack = Still(name)
				local after = TipRows(GameTooltip)
				if not (stillSkip and stillBack) then
					r:Log(("unit %s (%s): the mouse moved off during the refills: not counted, asked again")
						:format(name, tostring(unit)))
				else
					seen[name] = true
					if skipped > 0 then skippedOnce = true end
					local res = { name = name, labeled = labeled, skipped = skipped,
						gone = #Shown(during) == #Shown(before) - skipped,
						gap = Blanks(during) > Blanks(before), back = SameRows(before, after) }
					results[#results + 1] = res
					r:Log(("unit %s (%s): %d labeled lines to skip | before (%d): %s"):format(name, tostring(unit),
						labeled, #Shown(before), Joined(before)))
					r:Log(("  skipped %d (refill %s): %d rows: %s"):format(skipped, tostring(okR), #Shown(during),
						Joined(during)))
					r:Log(("  nothing skipped: %d rows: %s"):format(#Shown(after), Joined(after)))
					if skipped > 0 and #results == 1 then
						-- (The skipped look on screen, then back.)
						RefillSkipping(probe)
						r:Shot("quest lines skipped before they're added", { behind = GameTooltip })
						pcall(GameTooltip.RefreshData, GameTooltip)
					end
				end
			end
			probe.on = false
			local list = {}
			for kind in pairs(kindsSeen) do list[#list + 1] = kind end
			table.sort(list)
			r:Log("labels seen: " .. (#list > 0 and table.concat(list, ", ") or "none"))
			local tried, gone, gap, back = 0, true, false, true
			for _, res in ipairs(results) do
				r:Log(("%s: labeled %d, skipped %d | one row fewer each %s | a blank row %s | all back after %s")
					:format(res.name, res.labeled, res.skipped, tostring(res.gone), tostring(res.gap), tostring(res.back)))
				if res.skipped > 0 then
					tried = tried + 1
					gone = gone and res.gone
					gap = gap or res.gap
				end
				back = back and res.back
			end
			r:Verdict(tried > 0, ("quest lines skipped before they're added on %d unit(s)"):format(tried))
			if tried > 0 then
				r:Verdict(gone, "each skipped line was gone (one row fewer each)")
				r:Verdict(not gap, "no blank row where a line was skipped")
			end
			r:Verdict(#results > 0 and back, ("every unit's rows all back on the next refill (%d unit(s))")
				:format(#results))
			-- (No Reload button here: a reload inside a step cuts the run off,
			-- q8826. The hooks are off once the test ends; they cost a table
			-- a line till the next /reload.)
			r:Log("  the line hooks stay registered (off) till the next /reload: every tooltip line goes "
				.. "through the game's addon path meanwhile")
		end },
	},
})
