-- /cine debug questmedal: can Quest Vision's medal be made in the game? (Tools/quest-vision-menu-plan.md,
-- ledger Tools/tests/quest-vision-menu.md.) Stand by mobs you still need for a quest. Steps:
--   medal   our coin, a gold ring filled part way and the game's bag, on a quest mob's plate where the quest mark
--           goes: the ring at five fills (a paused cooldown: a very long one, not paused, drew nothing, run 1),
--           the bag three ways; the same ones big over a dark panel, whole and at 35%. Judged by the shots: a ring's
--           IsShown was true in run 1 while nothing was drawn. PASS/FAIL: paused still after 3 s; cost and garbage.
--   dim     the world dimmed by a texture of WorldFrame's own at 30, 50 and 70%, the medals up: shots.
--   fight   you kill ONE quest mob: every quest line of the plates near you and of the target read twice a second
--           (secret? words? kind? how many quests a mob?), a medal set and one made in the fight, and when the count
--           moved: the kill, the quest log's event, the log's number, the tooltip's number.
--   back    the plate setup put back (PASS/FAIL)
-- Into CinematicDB.questMedalTestLog. Dev copy only.
local ADDON_NAME, ns = ...
local Steps = ns.TestSteps
local Show = Steps.Show

local COIN = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\QuestMedal"
local RING = "Interface\\AddOns\\" .. ADDON_NAME .. "\\Textures\\QuestMedalRing"
local BAG = "Interface\\Cursor\\Crosshair\\UIPickupCrosshair2x"
local BAG_AT = { 31 / 512, 116 / 512, 10 / 256, 125 / 256 } -- (the bag alone in it: left, right, top, bottom)
local BAG_WIDE = 85 / 115 -- (its width to its height)

local function Secret(v) return issecretvalue and issecretvalue(v) or false end

-- One medal. add: the second bag's strength (0: none).
local function Medal(parent, size, add)
	local m = CreateFrame("Frame", nil, parent)
	m:SetSize(size, size)
	local coin = m:CreateTexture(nil, "BACKGROUND")
	coin:SetAllPoints()
	coin:SetTexture(COIN)
	local cooldown = CreateFrame("Cooldown", nil, m)
	cooldown:SetAllPoints()
	cooldown:SetSwipeTexture(RING)
	cooldown:SetSwipeColor(1, 1, 1, 1)
	cooldown:SetReverse(true)
	cooldown:SetDrawEdge(false)
	cooldown:SetDrawBling(false)
	cooldown:SetHideCountdownNumbers(true)
	m.cooldown = cooldown
	local top = CreateFrame("Frame", nil, m)
	top:SetAllPoints()
	top:SetFrameLevel(cooldown:GetFrameLevel() + 1)
	for i = 1, add > 0 and 2 or 1 do
		local bag = top:CreateTexture(nil, "ARTWORK", nil, i)
		bag:SetPoint("CENTER")
		bag:SetSize(size * 0.6 * BAG_WIDE, size * 0.6)
		bag:SetTexture(BAG)
		bag:SetTexCoord(unpack(BAG_AT))
		if i == 1 then m.bag = bag end
		if i == 2 then
			bag:SetBlendMode("ADD")
			bag:SetAlpha(add)
		end
	end
	return m
end

local function Fill(m, share)
	m.cooldown:Resume()
	m.cooldown:SetCooldown(GetTime() - share * 100, 100)
	m.cooldown:Pause()
end

-- What each medal in a row is: bag, share.
local ROW = {
	{ 0.5, 5 / 8 }, { 1, 5 / 8 }, { 0, 5 / 8 }, { 1, 1 / 8 }, { 1, 0.999 }, { 1, 0 },
}
local made = {}
local function HideAll()
	for _, m in ipairs(made) do m:Hide() end
	wipe(made)
end
local function Row(parent, size, place)
	local row = {}
	for i, spec in ipairs(ROW) do
		local m = Medal(parent, size, spec[1])
		place(m, i)
		Fill(m, spec[2])
		row[i], made[#made + 1] = m, m
	end
	return row
end

-- A quest mob's plate (the target's first): plate, unit, or nil. count: how many there are.
local function QuestPlate()
	local best, bestUnit, count = nil, nil, 0
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local unit = Steps.UnitOf(plate)
		if unit and plate.UnitFrame and ns.Reachable(plate) and ns.Flag(UnitCanAttack("player", unit)) and ns.IsQuestMob(unit) then
			count = count + 1
			if not best or ns.Flag(UnitIsUnit(unit, "target")) then best, bestUnit = plate, unit end
		end
	end
	return best, bestUnit, count
end
Steps.DefineNeed("questMobPlate", {
	ask = "Stand near a mob you still need for a quest, facing it, out of a fight. It goes on by itself.",
	read = function(_, info)
		local plate, _, count = QuestPlate()
		info.count, info.fight = count, InCombatLockdown() and true or false
		return plate ~= nil and not info.fight
	end,
	line = function(info) return ("%d quest mob plate(s)%s"):format(info.count or 0, info.fight and ", in a fight" or "") end,
})

-- The medals on the plate: the first where the quest mark goes, the rest left of it.
local function OnPlate(plate)
	local bar = plate.UnitFrame.HealthBarsContainer or plate.UnitFrame.healthBar or plate.UnitFrame
	return Row(plate.UnitFrame, 28, function(m, i)
		m:SetPoint("RIGHT", bar, "LEFT", -4 - (i - 1) * 32, 0)
		m:SetFrameLevel(bar:GetFrameLevel() + 5)
	end)
end

local function Ready(r)
	if ns.TestKit.PlateSetupMode ~= "crowd" then
		if not Steps.Need(r, "outOfFight") then return nil end
		r:PlateSetup("crowd")
	end
	if not Steps.Need(r, "questMobPlate") then return nil end
	return QuestPlate()
end

-- Every quest line of a unit's tooltip as one string, and how many objectives and quests. Nothing secret is joined.
local function QuestLines(unit)
	local kinds = Enum.TooltipDataLineType
	local ok, data = pcall(C_TooltipInfo.GetUnit, unit)
	if not ok or type(data) ~= "table" or type(data.lines) ~= "table" then return "no data: " .. Show(data), 0, 0, false end
	local out, objectives, quests, hidden = {}, 0, 0, false
	for _, line in ipairs(data.lines) do
		local kind = line.type
		if Secret(kind) then
			hidden = true
		elseif kind == kinds.QuestObjective or kind == kinds.QuestTitle then
			if kind == kinds.QuestTitle then quests = quests + 1 else objectives = objectives + 1 end
			if Secret(line.leftText) then hidden = true end
			out[#out + 1] = (kind == kinds.QuestTitle and "[" or "") .. Show(line.leftText) .. (kind == kinds.QuestTitle and "]" or "")
				.. (line.completed ~= nil and " completed=" .. Show(line.completed) or "")
		end
	end
	return table.concat(out, " / "), objectives, quests, hidden
end

-- The quest log's open objectives: text -> { kind, have, need }; a line for the log.
local function Objectives()
	local list, words = {}, {}
	for i = 1, C_QuestLog.GetNumQuestLogEntries() do
		local id = ns.LogQuestID(i)
		for n, o in ipairs(id and C_QuestLog.GetQuestObjectives(id) or {}) do
			if Secret(o.text) or Secret(o.numFulfilled) then
				words[#words + 1] = id .. ": secret"
			else
				list[id .. ":" .. n] = { kind = o.type, text = o.text, have = Steps.Num(o.numFulfilled), need = Steps.Num(o.numRequired) }
				if not o.finished then words[#words + 1] = ("%d:%d %s \"%s\""):format(id, n, tostring(o.type), tostring(o.text)) end
			end
		end
	end
	return list, table.concat(words, "; ")
end

local dim

ns.TestKit.Define({
	name = "questmedal",
	key = "questMedalTest",
	title = "Quest Vision: the medal",
	about = "Quest Vision's medal on a real nameplate, the world dimmed under it, and quest counts read in a fight",
	files = { "Visions/QuestMobs.lua" },
	needs = "Forever, open world: near mobs you still need for a quest (one with a count); you kill one",
	gamepad = false,
	settings = { "questVision" },
	context = function()
		local _, words = Objectives()
		return "open objectives: " .. words
	end,
	putBack = function()
		HideAll()
		if dim then dim:Hide() end
	end,
	steps = {
		{ key = "medal", title = "the medal on a nameplate", run = function(r)
			r:Set("questVision", false) -- (its own mark out of the medal's place)
			local plate, unit = Ready(r)
			if not plate then return r:Skip("no quest mob's plate") end
			r:Log("quest mob: " .. Show(UnitName(unit)) .. " | " .. (QuestLines(unit)))
			r:Log("nearest the bar first: 5/8 with half, full and plain bag, then full bag at 1/8, all, none")
			local ok, row = r:Probe("six medals on the plate", OnPlate, plate)
			if not ok then return r:Fail("a medal can't be made on a plate") end
			r:Probe("bag texture", row[1].bag.GetTexture, row[1].bag)
			r:Verdict(row[1].bag:GetTexture() ~= nil, "the game has the bag's picture by its path")
			r:Probe("IsPaused", row[1].cooldown.IsPaused, row[1].cooldown)
			r:Shot("medals on the plate")
			r:Sleep(3)
			r:Verdict(ns.Flag(row[1].cooldown:IsPaused()), "the ring still paused after 3 s")
			-- (Big and game size, over a dark panel: what each way draws.)
			local panel = CreateFrame("Frame", nil, UIParent)
			panel:SetSize(660, 170)
			panel:SetPoint("CENTER", 0, 160)
			Row(panel, 96, function(m, i) m:SetPoint("TOPLEFT", 10 + (i - 1) * 108, 0) end)
			Row(panel, 28, function(m, i) m:SetPoint("BOTTOMLEFT", 44 + (i - 1) * 108, 10) end)
			r:Shot("the same six big and at game size", { behind = panel })
			-- (Not on the plate: it was off the screen as run 1's faded shot was taken.)
			for i = #row + 1, #made do made[i]:SetAlpha(0.35) end
			r:Shot("the same at 35%: rings, coins and bags all faded alike?", { behind = panel })
			-- Cost: 20 made, then set 20 times each.
			local spare = CreateFrame("Frame", nil, UIParent)
			spare:Hide()
			local medals = {}
			local at = debugprofilestop()
			for i = 1, 20 do medals[i] = Medal(spare, 28, 0.5) end
			local makeMs = debugprofilestop() - at
			collectgarbage("stop")
			local before = collectgarbage("count")
			at = debugprofilestop()
			for _ = 1, 20 do for i = 1, 20 do Fill(medals[i], 0.5) end end
			local setMs, garbage = debugprofilestop() - at, collectgarbage("count") - before
			collectgarbage("restart")
			r:Log(("cost: a medal made %.3f ms, its ring set %.4f ms, garbage %.2f KB in 400 sets"):format(makeMs / 20, setMs / 400, garbage))
			panel:Hide()
			HideAll()
		end },
		{ key = "dim", title = "the world dimmed under the medals",
			proven = "questmedal run 1 (qe2c1): medals, names and plates bright at 30, 50 and 70%", run = function(r)
			r:Set("questVision", false)
			local plate = Ready(r)
			if not plate then return r:Skip("no quest mob's plate") end
			OnPlate(plate)
			dim = dim or WorldFrame:CreateTexture(nil, "BACKGROUND")
			dim:SetAllPoints(WorldFrame)
			dim:SetColorTexture(0, 0, 0, 1)
			for _, strength in ipairs({ 0, 0.3, 0.5, 0.7 }) do
				dim:SetAlpha(strength)
				dim:Show()
				r:Shot(("world dimmed %d%%"):format(strength * 100))
			end
			dim:Hide()
			HideAll()
			r:Log("judged by the shots: the world darker, the plates, names and medals not")
		end },
		{ key = "fight", title = "quest counts in a fight",
			proven = "questmedal run 1 (qe2c1): lines plain, a ring set and medals made in a fight, the count moved in it", run = function(r)
			r:Set("questVision", false)
			local plate = Ready(r)
			if not plate then return r:Skip("no quest mob's plate") end
			local row = OnPlate(plate)
			local began, words = Objectives()
			r:Log("quest log before: " .. words)
			local seen, most, inFight, hiddenInFight, moved = {}, 0, 0, 0, nil
			local setInFight, madeInFight, fought
			local lastTip = {}
			local function Look()
				local fighting = InCombatLockdown() and true or false
				if fighting and not fought then
					fought = true
				end
				for _, each in ipairs(C_NamePlate.GetNamePlates() or {}) do
					local unit = Steps.UnitOf(each)
					if unit and ns.Flag(UnitCanAttack("player", unit)) then
						local text, objectives, quests, hidden = QuestLines(unit)
						if objectives > 0 or hidden then
							if fighting then
								inFight = inFight + 1
								if hidden then hiddenInFight = hiddenInFight + 1 end
							end
							most = math.max(most, objectives)
							if lastTip[unit] ~= text then
								lastTip[unit] = text
								local line = ("%s | %d objective(s), %d quest(s) | %s"):format(Show(UnitName(unit)), objectives, quests, text)
								if not seen[line .. tostring(fighting)] then
									seen[line .. tostring(fighting)] = true
									r:Log(("tooltip %s: %s | guid %s | quest mob %s"):format(fighting and "IN A FIGHT" or "calm", line,
										Secret(UnitGUID(unit)) and "secret" or "plain", tostring(ns.IsQuestMob(unit))))
								end
							end
						end
					end
				end
				if fighting and setInFight == nil then
					setInFight = pcall(Fill, row[1], 6 / 8)
					-- (On your target's plate now, if it's another one: a whole row made in the fight.)
					HideAll()
					madeInFight = pcall(function() OnPlate((QuestPlate() or plate)) end)
				end
				if not moved then
					local list = Objectives()
					for key, now in pairs(list) do
						local was = began[key]
						if was and was.have and now.have and now.have > was.have then
							moved = ("%s %s: %d -> %d of %s"):format(key, tostring(now.kind), was.have, now.have, tostring(now.need))
							r:Log("quest log's number moved, " .. (fighting and "in the fight" or "out of it") .. ": " .. moved)
						end
					end
				end
				return moved
			end
			local watcher = CreateFrame("Frame")
			for _, event in ipairs({ "QUEST_LOG_UPDATE", "UNIT_QUEST_LOG_CHANGED", "QUEST_WATCH_UPDATE", "UI_INFO_MESSAGE", "PLAYER_REGEN_DISABLED",
				"PLAYER_REGEN_ENABLED", "LOOT_OPENED" }) do pcall(watcher.RegisterEvent, watcher, event) end
			watcher:SetScript("OnEvent", function(_, event, a, b)
				r:Log(("event %s %s %s"):format(event, Show(a), Show(b)))
			end)
			local nextLook = 0
			local function Every()
				if GetTime() < nextLook then return moved end
				nextLook = GetTime() + 0.4
				return Look()
			end
			local GIVE_UP = "Its count won't move"
			local _, answer = r:WaitFor("Target a quest mob and fight it", { check = function() Every() return fought end, buttons = { GIVE_UP } })
			if answer ~= GIVE_UP then
				r:Shot("the medals in the fight, on a mob that moves")
				if not moved then r:WaitFor("Kill it (loot it if the quest needs an item)", { check = Every, buttons = { GIVE_UP } }) end
				r:Sleep(3) -- (the tooltip's number can come after the log's)
				Look()
			end
			watcher:UnregisterAllEvents()
			r:Log(("read in the fight: %d times a mob with quest lines, %d of them secret; most objectives on one mob %d"):format(
				inFight, hiddenInFight, most))
			if inFight == 0 then r:Skip("no quest mob's lines met in a fight")
			else r:Verdict(hiddenInFight == 0, "quest lines read plain in an open-world fight") end
			if fought then
				r:Verdict(setInFight == true, "a ring set in a fight")
				r:Verdict(madeInFight == true, "a medal made in a fight")
				r:Verdict(moved ~= nil, "a count moved: " .. tostring(moved))
			end
			if most < 2 then r:Skip("no mob on two objectives met (known plain out of a fight: q6cb0)") end
			HideAll()
		end },
		{ key = "back", title = "the plate setup put back", run = function(r)
			HideAll()
			if not Steps.Need(r, "outOfFight") then return end
			if r:PlateSetupEnd() == nil then r:Log("no plate setup to put back") end
		end },
	},
})
