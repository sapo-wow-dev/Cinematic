-- /cine debug questpage: Quest Vision's one page and what it draws in the world (Tools/quest-vision-menu-plan.md, ledger
-- Tools/tests/quest-vision-menu.md). Offline (questpage.lua, questmarks.lua, questpagematrix.lua) every control changes
-- its setting and every rule holds; here what only the game shows: real letters, the art, a real mob, what it costs.
--   1 page    as a new player: off, turned on by its own switch, all five rows on (PASS/FAIL); each row open: words and
--             controls clear of each other (PASS/FAIL), shots; the picture's story playing, shots
--   2 looks   every mark and light at game size, whole and at 35% (does the ring fade with its medal?), over a panel: shots
--   3 world   by a quest mob: its mark in each look (PASS/FAIL, shots), none on anyone who isn't one (PASS/FAIL), a burst
--             on it; then with CineMode on: Quest Sense lights them, darkens the world, ends (PASS/FAIL, shots)
--   4 kill    you kill ONE quest mob: how far along its mark says against the log's count (PASS/FAIL); a burst hung on
--             the dead mob's mark and one over you, both held still: a shot (which can be seen?)
--   5 cost    ms and garbage: the picture's frame, a mark set again, the light (logged, a limit each: PASS/FAIL)
--   6 back    the plate setup put back (PASS/FAIL)
-- Into CinematicDB.questPageTestLog. Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps
local ROWS = { "marks", "objects", "sense", "item", "dialogue" }
local FIVE = { "questMobsMark", "questObjectGlow", "questSense", "questItemButton", "questTalk" }

local function Ours(key)
	if key == "targetQuestIcon" then return true end
	for _, part in ipairs({ "Item", "Talk", "Mark", "Mobs", "Object", "Sense" }) do
		if key:find("^quest" .. part) then return true end
	end
	return false
end
-- Every setting of the page as a new player has it (the run's undo keeps yours), the page itself on or off.
local function AsNew(r, on)
	for key, value in pairs(ns.DEFAULTS) do
		if type(key) == "string" and type(value) ~= "table" and ns.db[key] ~= value and Ours(key) then r:Set(key, value) end
	end
	r:Set("visionsAll", true)
	r:Set("handlePlates", true)
	r:Set("outsideCineQuest", true)
	r:Set("questVision", on)
	ns.BumpSettings()
end
local function Open(r)
	if InCombatLockdown() then r:Skip("in a fight: the settings stay shut") return nil end
	if ns.MakeLazyPages then ns.MakeLazyPages("questpage test", { { canvas = ns.SettingsPageCanvas("Quest Vision") } }) end
	ns.OpenOptions("Quest Vision")
	local P = ns.cardPages and ns.cardPages["Quest Vision"]
	if not P then r:Fail("no Quest Vision page") return nil end
	-- (Seen, not only shown: an off card fades the page under it.)
	local up = r:WaitStable(function() return P.pictureFrame:IsVisible() end, 0.3, 6, 0.1)
	if not r:Verdict(up, "the page is up") then return nil end
	return P
end
-- What's wrong on the page now: a word cut or a control over another, of the lines shown.
local function Wrong(r, P)
	local list = {}
	if ns.noRealLayout then return list end -- (offline: nothing to measure)
	local function Look(card)
		for _, row in ipairs(card.lines) do
			if row.label and row:IsVisible() then
				if row.text and row.text:IsTruncated() then list[#list + 1] = row.label .. " cut" end
				if row.value and row.value:IsTruncated() then list[#list + 1] = row.label .. "'s words cut" end
				local control = row.switch or row.slider or row.button or row.picks
				if type(control) == "table" and control.IsVisible and control:IsVisible() then
					for _, hit in ipairs(r:Overlaps(control, row) or {}) do list[#list + 1] = row.label .. ": over " .. tostring(hit) end
				end
			end
			if row.sub and row.list.open == row then Look(row.sub) end
		end
	end
	for _, card in ipairs(P.cards) do Look(card) end
	return list
end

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
Steps.DefineNeed("questPageMob", {
	ask = "Stand near a mob you still need for a quest, facing it, out of a fight. It goes on by itself.",
	read = function(_, info)
		local plate, _, count = QuestPlate()
		info.count, info.fight = count, InCombatLockdown() and true or false
		return plate ~= nil and not info.fight
	end,
	line = function(info) return ("%d quest mob plate(s)%s"):format(info.count or 0, info.fight and ", in a fight" or "") end,
})
local function Ready(r)
	if ns.TestKit.PlateSetupMode ~= "crowd" then
		if not Steps.Need(r, "outOfFight") then return false end
		r:PlateSetup("crowd")
	end
	ns.TestKit.CloseSettings()
	return Steps.Need(r, "questPageMob")
end
-- The marks up in the world now: { texture, unit, quest mob } each; how many sit on someone who isn't a quest mob.
local function Marks()
	local list, stray = {}, 0
	for texture, what in pairs(ns.QuestMarkShows()) do
		if what.unit and ns.Flag(texture:IsVisible()) and ns.Flag(texture:GetParent():IsVisible()) then
			local quest = ns.IsQuestMob(what.unit) or ns.IsPassiveQuestMob and ns.IsPassiveQuestMob(what.unit) or false
			list[#list + 1] = { texture, what.unit, quest, what }
			if not quest then stray = stray + 1 end
		end
	end
	return list, stray
end
local function Panel()
	local panel = CreateFrame("Frame", nil, UIParent)
	panel:SetSize(640, 260)
	panel:SetPoint("CENTER", 0, 120)
	return panel
end

local shown = {} -- (what the test itself put up)
ns.TestKit.Define({
	name = "questpage",
	key = "questPageTest",
	title = "Quest Vision: the new page",
	about = "Quest Vision's one page as a new player gets it, its marks on real mobs, Quest Sense and the burst",
	files = { "Visions/QuestPage.lua", "Visions/QuestMarks.lua", "Visions/QuestMobs.lua", "Visions/QuestSense.lua", "Visions/QuestGlow.lua",
		"Visions/QuestTalk.lua" },
	needs = "Open world, near mobs you still need for a quest (one with a count); you kill one",
	gamepad = false,
	settings = { "questVision", "visionsAll", "handlePlates", "outsideCineQuest" },
	putBack = function()
		if ns.StopQuestSense then ns.StopQuestSense() end
		for _, frame in ipairs(shown) do frame:Hide() end
		wipe(shown)
	end,
	steps = {
		{ key = "page", title = "the page, as a new player", handsOff = true,
			proven = "questpage run 3 (q42b6): five rows on, nothing cut or covered, the Key box's words", run = function(r)
			r:Verdict(CinematicDB.questPageV1 == true, "the update of old saves ran")
			local yours = {}
			for _, key in ipairs({ "questVision", "questMarkLook", "questMarkStyle", "questMobsMark", "questObjectGlow", "questObjectLook",
				"questSense", "questItemButton", "questTalk", "handlePlates" }) do yours[#yours + 1] = key .. "=" .. tostring(ns.db[key]) end
			r:Log("yours after it: " .. table.concat(yours, " "))
			AsNew(r, false)
			local P = Open(r)
			if not P then return end
			r:Shot("the page off", { behind = SettingsPanel })
			r:Set("questVision", true)
			ns.BumpSettings()
			if ns.lowHealthKit then ns.lowHealthKit.Refresh() end
			r:Sleep(1)
			r:Verdict((Steps.Num(P.pictureFrame:GetEffectiveAlpha()) or 0) > 0.9, "the page is seen, no off card over it")
			local off = {}
			for _, key in ipairs(FIVE) do if ns.db[key] ~= true then off[#off + 1] = key end end
			r:Verdict(#off == 0, "turned on, all five rows are on: " .. (#off == 0 and "yes" or table.concat(off, ", ")))
			r:Shot("the page on", { behind = SettingsPanel })
			for _, id in ipairs(ROWS) do
				P.Open(P.rows[id], true)
				r:Sleep(0.4)
				local wrong = Wrong(r, P)
				r:Verdict(#wrong == 0, id .. " open: nothing cut or covered " .. table.concat(wrong, "; "))
				if id == "sense" then
					r:Verdict(P.senseKey and ns.Flag(P.senseKey:IsVisible()) == true and (P.senseKey:GetText() or "") ~= "",
						"Quest Sense's key button is there, with its words")
				end
				r:Shot(id .. " open", { behind = SettingsPanel })
				P.Open(P.rows[id], false)
			end
			-- (The story at its moments, held still.)
			for _, at in ipairs({ 2.5, 4.8, 7.5, 11 }) do
				P.alive:Hide()
				P.story.Draw(at, nil, true, at)
				r:Shot(("the picture at %.1f s"):format(at), { behind = SettingsPanel })
			end
			P.story.Draw(nil, nil, true)
			ns.TestKit.CloseSettings()
		end },
		{ key = "looks", title = "every look at game size", handsOff = true,
			proven = "questpage run 2 (q3967): every look drawn, rings fade with their medals", run = function(r)
			AsNew(r, true)
			local panel = Panel()
			shown[#shown + 1] = panel
			local faded = CreateFrame("Frame", nil, panel)
			faded:SetAllPoints()
			for i, look in ipairs({ "medal", "medal", "medal", "bang", "beacon", "icon", "diamond", "own" }) do
				local x = 40 + (i - 1) * 78
				local size = ns.QuestMarkSize(false, look)
				local kind = ({ "kill", "loot", "talk" })[i] or "loot"
				for line, host in ipairs({ panel, panel, faded }) do
					local holder = CreateFrame("Frame", nil, host)
					local big = line == 1 and 2 or 1
					holder:SetSize(size * big, size * big)
					holder:SetPoint("CENTER", panel, "TOPLEFT", x, line == 1 and -45 or line == 2 and -115 or -165)
					local texture = holder:CreateTexture(nil, "OVERLAY")
					texture:SetAllPoints()
					ns.PaintQuestLook(texture, look, "enemy", size * big, kind, 5 / 8)
				end
			end
			faded:SetAlpha(0.35)
			for i, look in ipairs({ "light", "ring", "flare" }) do
				local light = ns.NewQuestLight(panel)
				light:SetPoint("CENTER", panel, "TOPLEFT", 120 + (i - 1) * 190, -245)
				light:SetScale(0.6)
				light.Set(look)
				light.Draw(1.4)
			end
			r:Shot("every look: twice as big, game size, at 35%; the three lights", { behind = panel })
			panel:Hide()
		end },
		{ key = "world", title = "by a quest mob",
			proven = "questpage run 3 (q42b6): marks only while Quest Sense is lit, CineMode on", run = function(r)
			AsNew(r, true)
			if not Ready(r) then return r:Skip("no quest mob") end
			local words = {}
			for _, look in ipairs(r:Proven("q3967: all six looks up on a quest mob, none elsewhere") and { "medal" }
				or { "medal", "bang", "beacon", "icon", "diamond", "own" }) do
				r:Set("questMarkLook", look)
				ns.RepaintQuestMarks()
				ns.BumpSettings()
				r:Sleep(1.2)
				local list, stray = Marks()
				local drawn = 0
				for _, mark in ipairs(list) do
					local art = ns.QuestMarkArt(mark[1])
					if (art and art:IsShown() or false) == ns.QuestLookDrawn(look) then drawn = drawn + 1 end
				end
				r:Verdict(#list > 0 and drawn == #list, ("%s: %d mark(s) up, %d drawn its way"):format(look, #list, drawn))
				r:Verdict(stray == 0, ("%s: none on anyone who isn't a quest mob (%d)"):format(look, stray))
				if look == "medal" then
					for _, mark in ipairs(list) do
						words[#words + 1] = ("%s: %s %s"):format(Steps.Show(UnitName(mark[2])), tostring(mark[4].kind), tostring(mark[4].share))
					end
				end
				r:Shot(look .. " in the world")
			end
			r:Log("medals: " .. table.concat(words, "; "))
			r:Set("questMarkLook", "medal")
			ns.RepaintQuestMarks()
			local first = Marks()[1]
			if first then
				local at = debugprofilestop()
				for _ = 1, 500 do ns.SetQuestMark(first[1], first[2]) end
				r:Log(("a mark set again with nothing new: %.4f ms"):format((debugprofilestop() - at) / 500))
			end
			if first and not r:Proven("q3967: a burst plays on a mark that's up, gone after 1.2 s") then
				ns.PlayQuestBurst(first[1])
				r:Sleep(0.1)
				r:Verdict(ns.QuestBurstPlaying() ~= nil, "a burst plays on a mark that's up")
				r:Sleep(1.4)
				r:Verdict(ns.QuestBurstPlaying() == nil, "and is gone after 1.2 s")
				-- (A shot takes longer than a burst lasts: one held still.)
				local held = ns.NewQuestBurst(WorldFrame)
				shown[#shown + 1] = held
				held:SetPoint("CENTER", first[1], "CENTER")
				held.At(0.3)
				r:Shot("a burst on a mark, held at 0.3 s")
				held:Hide()
			end
			-- Quest Sense, CineMode on (the user always plays in it): your marks only while it's lit.
			r:Set("questSenseOnly", true)
			ns.BumpSettings()
			if not Steps.Cine(r, true) then return end
			r:Verdict(#Marks() == 0, ("CineMode on, Marks show only then: none before (%d)"):format(#Marks()))
			r:Shot("CineMode on, before Quest Sense")
			r:Set("questSenseTime", 15)
			_G.Cinematic_QuestSense()
			r:Sleep(1.5)
			local lit, left, level = ns.QuestSenseState()
			local lights, stray = Marks()
			r:Verdict(lit and math.abs(level - ns.db.questSenseDim) < 0.02, ("Quest Sense lit: %.0f%% dark, %.1f s left"):format((level or 0) * 100, left or 0))
			r:Verdict(#lights > 0 and stray == 0, ("it lights the marks: %d, %d on someone else"):format(#lights, stray))
			r:Shot("Quest Sense lit")
			_G.Cinematic_QuestSense()
			r:Sleep(2.5)
			lit, _, level = ns.QuestSenseState()
			r:Verdict(not lit and level == 0 and #Marks() == 0, ("its key again ends it: dark %.2f, marks %d"):format(level or -1, #Marks()))
			r:Set("questSenseOnly", false)
			Steps.Cine(r, false)
		end },
		{ key = "kill", title = "one quest mob killed",
			proven = "questpage run 3 (q42b6): marks at the log's count after a kill", run = function(r)
			AsNew(r, true)
			if not Ready(r) then return r:Skip("no quest mob") end
			local GIVE_UP = "Can't do it"
			local gone, last, before
			local _, answer = r:WaitFor("Target a quest mob and kill it", { buttons = { GIVE_UP }, check = function()
				for texture, what in pairs(ns.QuestMarkShows()) do
					if what.unit and what.unit ~= "target" and ns.Flag(UnitExists(what.unit)) and ns.Flag(UnitIsUnit(what.unit, "target"))
						and ns.Flag(texture:IsVisible()) then last, before = texture, what.share end
				end
				gone = last and (ns.Flag(UnitIsDead("target")) or not ns.Flag(UnitExists("target"))) and not ns.Flag(last:IsVisible())
				return gone
			end })
			if answer == GIVE_UP then return r:Skip("no kill") end
			if not r:Proven("q3967: a burst on the dead mob's mark isn't drawn, one over you is") then
			-- (One hung on the dead mob's mark, twice as big; one over you. Which can be seen?)
			local hung = ns.NewQuestBurst(WorldFrame)
			shown[#shown + 1] = hung
			local ok = pcall(hung.SetPoint, hung, "CENTER", last, "CENTER")
			hung:SetScale(2)
			hung.At(0.3)
			local over = ns.NewQuestBurst(WorldFrame) -- (where the addon's plays with no mark up)
			shown[#shown + 1] = over
			over:SetPoint("CENTER", WorldFrame, "CENTER", 0, 60)
			over.At(0.3)
			r:Log(("the dead mob's mark: hung %s, plate shown %s, how far along before %s"):format(tostring(ok), Steps.Show(last:IsVisible()), tostring(before)))
			r:Probe("the hung burst's rect", hung.IsRectValid or function() return "no IsRectValid" end, hung)
			r:Shot("big burst at the dead mob if it can be, small one over you")
			hung:Hide()
			over:Hide()
			end
			r:Sleep(3)
			-- (Another one you need, its count begun: its ring says how far along. None was near in run 2.)
			if not Steps.Need(r, "questPageMob") then return end
			r:Sleep(1)
			-- Each mark up now against the log's count for the same objective.
			local right, wrong = 0, {}
			for _, mark in ipairs((Marks())) do
				local goal = ns.QuestMobGoal(mark[2])
				if goal and goal.share then
					if mark[4].share == goal.share then right = right + 1 else wrong[#wrong + 1] = tostring(mark[4].share) .. " not " .. tostring(goal.share) end
				end
			end
			if right + #wrong == 0 then r:Skip("no marked mob with a count left near you")
			else r:Verdict(#wrong == 0, ("after the kill %d mark(s) at the log's count %s"):format(right, table.concat(wrong, "; "))) end
		end },
		{ key = "cost", title = "what it costs", handsOff = true,
			proven = "questpage run 2 (q3967): picture 0.025 ms, light 0.007, burst 0.020", run = function(r)
			if InCombatLockdown() then return r:Skip("in a fight") end
			AsNew(r, true)
			local P = Open(r)
			if not P then return end
			local function Time(name, times, limit, fn)
				collectgarbage("stop")
				local kb, at = collectgarbage("count"), debugprofilestop()
				for i = 1, times do fn(i) end
				local ms = (debugprofilestop() - at) / times
				kb = (collectgarbage("count") - kb) / times
				collectgarbage("restart")
				r:Verdict(ms < limit, ("%s: %.4f ms, %.3f KB (limit %.2f ms)"):format(name, ms, kb, limit))
			end
			P.Open(P.rows.objects, true)
			Time("the page's picture, a frame with its light moving", 200, 0.3, function(i) P.story.Draw(nil, "objects", true, i / 60) end)
			P.Open(P.rows.objects, false)
			ns.TestKit.CloseSettings()
			local first = Marks()[1]
			if first then
				Time("a mark set again with nothing new", 500, 0.05, function() ns.SetQuestMark(first[1], first[2]) end)
			end
			local light = ns.NewQuestLight(UIParent)
			shown[#shown + 1] = light
			light:SetPoint("CENTER")
			light.Set("light")
			Time("an object's light, a frame", 500, 0.1, function(i) light.Draw(i / 60) end)
			light:Hide()
			local burst = ns.NewQuestBurst(UIParent)
			shown[#shown + 1] = burst
			burst:SetPoint("CENTER")
			Time("a burst's frame", 200, 0.15, function(i) burst.At(i / 200) end)
			burst:Hide()
		end },
		{ key = "back", title = "the plate setup put back", handsOff = true, run = function(r)
			if not Steps.Need(r, "outOfFight") then return end
			if r:PlateSetupEnd() == nil then r:Log("no plate setup to put back") end
		end },
	},
})
