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
--   objects  at a quest object (the Fishing Traps of A Net Disaster): Quest Sense lights one nothing knows yet, near and
--             far shots of its light; you walk 30 yards away and back: how far it's still found, behind you and in front
--             (logged, PASS/FAIL it's found at all); you loot it: its kind remembered (PASS/FAIL)
--   answer   wherever you are, then by a quest mob, CineMode on: Quest Sense's animation, its key again for each shot: gathering, the burst, the
--             marks answering, out, a soft ring; the burst close in and far out (does it start at your feet? logged: where
--             it's put, the zoom, the tilt); the marks bigger while it's lit and back after (PASS/FAIL); ms a frame; the page
--   sheet   the page's picture of the dialogue in each look (shots)
--   talk    you open ONE quest at a quest giver, and leave it open: the real dialogue as parchment (one sheet, a page
--             turned, a row lit, the card beside it and apart) and in the other looks (PASS/FAIL, shots)
--   back    the plate setup put back (PASS/FAIL)
-- Into CinematicDB.questPageTestLog. Dev copy only.
local _, ns = ...
local Steps = ns.TestSteps
-- (Quest Sense is hidden for now, ns.questSenseParked: its row and steps left out.)
local ROWS = { "marks", "objects", "sense", "item", "dialogue" }
-- (The item button and Dialogue: off and no row for a new player, as Quest objects: ns.QuestRowShown.)
local KEPT = { item = "questItemButton", dialogue = "questTalk", objects = "questObjectGlow" }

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
-- A mob up near you with two objectives open: its unit, its two goals.
local function TwoMob()
	for _, plate in ipairs(C_NamePlate.GetNamePlates() or {}) do
		local unit = Steps.UnitOf(plate)
		if unit and plate.UnitFrame and ns.Reachable(plate) and ns.IsQuestMob(unit) then
			local goal, second = ns.QuestMobGoal(unit)
			if second then return unit, goal, second end
		end
	end
end
Steps.DefineNeed("questPageTwo", {
	ask = "Stand near a mob you need for TWO quest objectives (a Southsea Pirate: hats and kills), facing it, out of a fight.",
	read = function(_, info)
		info.fight = InCombatLockdown() and true or false
		info.two = TwoMob() ~= nil
		return info.two and not info.fight
	end,
	line = function(info) return ("a mob with two open: %s%s"):format(info.two and "yes" or "no", info.fight and ", in a fight" or "") end,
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

-- The usable object soft targeting has now: its guid, kind and name.
local function SoftObject()
	local ok, guid = pcall(UnitGUID, "softinteract")
	if not ok or type(guid) ~= "string" or issecretvalue and issecretvalue(guid) then return nil end
	local what, _, _, _, _, id = strsplit("-", guid)
	if what ~= "GameObject" then return nil end
	return guid, tonumber(id), Steps.Show(UnitName("softinteract"))
end
local function Yards(from)
	local ok, y, x = pcall(UnitPosition, "player")
	x, y = ok and Steps.Num(x), ok and Steps.Num(y)
	if not (x and y) then return nil end
	if not from then return { x = x, y = y } end
	return math.sqrt((x - from.x) ^ 2 + (y - from.y) ^ 2)
end
Steps.DefineNeed("questObjectNear", {
	ask = "Stand right beside a Fishing Trap you still need (A Net Disaster), facing it, out of a fight. Don't loot it yet.",
	read = function(_, info)
		local guid, _, name = SoftObject()
		info.name, info.fight, info.why = name, InCombatLockdown() and true or false, ns.QuestGlowWhy()
		return guid ~= nil and not info.fight and info.why:find("wanted true", 1, true) ~= nil
	end,
	line = function(info) return ("object %s%s; %s"):format(tostring(info.name), info.fight and ", in a fight" or "", tostring(info.why)) end,
})
local kindsWas -- (what your character had learned, put back over the test's)

local function ObjectsStep(r)
	if ns.questSenseParked then return r:Skip("Quest Sense is hidden for now") end
	if not Steps.Need(r, "outOfFight") then return end
	AsNew(r, true)
	r:Set("questObjectGlow", true) -- (off for a new player, its row not there)
	if not kindsWas then kindsWas = { ns.chardb.questObjectKinds } end
	ns.chardb.questObjectKinds = nil
	-- (The page's own picture: its light over the crate, not on the ground.)
	local P = Open(r)
	if P then
		P.Open(P.rows.objects, true)
		r:Sleep(1)
		r:Shot("the page, Quest objects open", { behind = _G.SettingsPanel })
		P.Open(P.rows.objects, false)
	end
	ns.TestKit.CloseSettings()
	if not Steps.Cine(r, true) then return end
	if not Steps.Need(r, "questObjectNear") then return Steps.Cine(r, false) end
	local _, kind, name = SoftObject()
	r:Log(("the object: %s, kind %s; before Quest Sense: %s"):format(tostring(name), tostring(kind), ns.QuestGlowWhy()))
	for _, line in ipairs(ns.QuestGlowFacts()) do r:Log("  fact: " .. line) end
	-- Lit with nothing known of it.
	ns.StartQuestSense(600)
	r:Sleep(1.5)
	r:Verdict(ns.QuestGlowShown(), "Quest Sense: a light by the object you're at: " .. ns.QuestGlowWhy())
	r:Verdict(tonumber(GetCVar("SoftTargetInteractRange")) == 40 and GetCVar("SoftTargetInteractArc") == "2",
		("it looks further, all around: range %s, arc %s"):format(tostring(GetCVar("SoftTargetInteractRange")), tostring(GetCVar("SoftTargetInteractArc"))))
	-- (Stopped by its own error, run q4053: the walk after it told nothing for sure.)
	if ns.IsSuspended() or not ns.QuestGlowShown() then
		r:Fail("no light, or Cinematic stopped itself: the walk is left out")
		ns.StopQuestSense()
		return Steps.Cine(r, false)
	end
	r:Shot("Quest Sense, right beside the object")
	local guid
	guid, kind = SoftObject()
	local from = Yards()
	if not (guid and from) then
		r:Fail("the object or your place can't be read")
		ns.StopQuestSense()
		return Steps.Cine(r, false)
	end
	-- Away and back: found how far behind you, and from how far in front.
	local out, back, far, farShot, lastLine, others = 0, 0, 0, false, nil, {}
	r:Prompt("Walk straight away from the trap for about 30 yards, then turn round and walk back to it. It goes on by itself.")
	local till = GetTime() + 180
	while GetTime() < till do
		local yards = Yards(from) or 0
		local now, _, its = SoftObject()
		far = math.max(far, yards)
		local coming = far >= 25 and yards < far - 3
		if now == guid then
			if coming then back = math.max(back, yards) else out = math.max(out, yards) end
		elseif now then
			others[now] = ("%s at %.0f yd"):format(tostring(its), yards)
		end
		local line = ("%2.0f yd %s: %s, lit %s"):format(yards, coming and "back" or "out", now == guid and "the trap" or now and "another" or "nothing", tostring(ns.QuestGlowShown()))
			.. (" (asks %s yd, arc %s)"):format(tostring(GetCVar("SoftTargetInteractRange")), tostring(GetCVar("SoftTargetInteractArc")))
		if line ~= lastLine then
			lastLine = line
			r:Log("  " .. line)
			r:Sub(("%.0f yards from it%s. Your turn."):format(yards, coming and ", walk back to it" or far >= 25 and ", turn round now" or ", keep walking"))
		end
		if coming and ns.QuestGlowShown() and yards > 4 and not farShot then
			farShot = true
			r:Shot(("lit from %.0f yards, walking back"):format(yards))
		end
		if coming and yards < 3 then break end
		r:Sleep(0.2)
	end
	r:Verdict(far >= 25, ("you walked %.0f yards away"):format(far))
	r:Verdict(back > 0, -- (behind you never: the game's own, run qf245)
		 ("found behind you up to %.0f yards, in front from %.0f yards"):format(out, back))
	for _, text in pairs(others) do r:Log("  another object picked: " .. text) end
	r:Log("at the end: " .. ns.QuestGlowWhy())
	ns.StopQuestSense()
	r:Sleep(1.5)
	r:Verdict(tonumber(GetCVar("SoftTargetInteractRange")) == 20 and GetCVar("SoftTargetInteractArc") == "1",
		("Quest Sense over: range %s, arc %s"):format(tostring(GetCVar("SoftTargetInteractRange")), tostring(GetCVar("SoftTargetInteractArc"))))
	-- Looted: its kind remembered. (From the tooltip too, if the mouse is over it: which one is in the log.)
	ns.chardb.questObjectKinds = nil
	local function Learned()
		local _, kinds = next(ns.chardb.questObjectKinds or {})
		return kinds and next(kinds) ~= nil
	end
	local byTip
	local _, answer = r:WaitFor("Now loot the trap.", { buttons = { "Can't do it" }, check = function()
		if Learned() and byTip == nil then
			byTip = not (_G.LootFrame and _G.LootFrame:IsShown()) and GameTooltip:IsShown() and true or false
		end
		return Learned()
	end })
	if answer == "Can't do it" then
		r:Skip("the trap wasn't looted")
	else
		r:Sleep(2) -- (a second quest's thing in it counts a moment later)
		local ours, what = false, {}
		for questID, kinds in pairs(ns.chardb.questObjectKinds or {}) do
			for learned, objective in pairs(kinds) do
				ours = ours or learned == kind
				what[#what + 1] = ("kind %s for quest %s, objective %s"):format(tostring(learned), tostring(questID), tostring(objective))
			end
		end
		r:Verdict(ours, ("remembered: %s (the tooltip was up: %s)"):format(table.concat(what, "; "), tostring(byTip)))
	end
	Steps.Cine(r, false)
end

local function AnswerStep(r)
	if ns.questSenseParked then return r:Skip("Quest Sense is hidden for now") end
	AsNew(r, true)
	local P = not r:Proven("q1487: the page's picture plays it") and Open(r)
	if P then
		P.Open(P.rows.sense, true)
		r:Sleep(4.4) -- (its picture plays it over and over, 4.4 s each)
		r:Shot("the page, Quest Sense open, playing", { behind = _G.SettingsPanel, before = 0.4 })
		P.Open(P.rows.sense, false)
	end
	-- (All but the marks wherever you are: q1487 stood in Stormwind, waiting for a mob, and showed nothing.)
	ns.TestKit.CloseSettings()
	if not Steps.Need(r, "outOfFight") then return end
	if not Steps.Cine(r, true) then return end
	r:Prompt("Stand still. HANDS OFF.", nil, nil, nil, true)
	r:Set("questSenseTime", 15)
	local zoom0 = GetCameraZoom()
	local function Where()
		local _, _, _, _, wave = ns.QuestSenseState()
		return ("wave at %s, %s; zoom %s; across %s; tilt %s"):format(Steps.Show(wave and wave.x), Steps.Show(wave and wave.y),
			Steps.Show(GetCameraZoom()), Steps.Show(ns.ShoulderYouShift and ns.ShoulderYouShift()),
			Steps.Show(ns.ShoulderTilt and ns.ShoulderTilt.Lift(GetCameraZoom(), 1)))
	end
	local function At(seconds, label)
		ns.StopQuestSense()
		r:Sleep(1.6)
		_G.Cinematic_QuestSense()
		r:Shot(label, { before = seconds })
		r:Log(("  %s: %s"):format(label, Where()))
	end
	At(0.14, "gathering at your feet")
	At(0.3, "the burst")
	At(0.6, "the wave, half way")
	At(1.0, "the wave far out")
	At(2.6, "a soft ring, 2 s on")
	-- (Its frame, the wave up and between waves.)
	local loop = select(7, ns.QuestSenseState())
	local Step = loop:GetScript("OnUpdate")
	local function Cost(what)
		collectgarbage("stop")
		local kb, at = collectgarbage("count"), debugprofilestop()
		for _ = 1, 100 do Step(loop, 0) end
		local ms = (debugprofilestop() - at) / 100
		kb = (collectgarbage("count") - kb) / 100
		collectgarbage("restart")
		r:Verdict(ms < 0.15, ("a frame, %s: %.4f ms, %.3f KB (limit 0.15 ms)"):format(what, ms, kb))
	end
	ns.StopQuestSense()
	r:Sleep(1.6)
	_G.Cinematic_QuestSense()
	r:Sleep(0.5)
	Cost("the wave running")
	r:Sleep(1.2)
	Cost("between rings")
	-- (The burst from close in and far out: at your feet at each?)
	for _, zoom in ipairs({ 5, 16 }) do
		local off = zoom - GetCameraZoom()
		if off > 0 then CameraZoomOut(off) else CameraZoomIn(-off) end
		r:Sleep(2.5)
		At(0.3, ("the burst, zoom %d"):format(zoom))
	end
	local off = zoom0 - GetCameraZoom()
	if off > 0 then CameraZoomOut(off) else CameraZoomIn(-off) end
	ns.StopQuestSense()
	r:Sleep(2)
	r:Verdict(not ns.IsSuspended(), "Cinematic is still running")
	local lit, _, level, looping = ns.QuestSenseState()
	r:Verdict(not lit and level == 0 and not looping, ("over: dark %.2f, its loop %s"):format(level or -1, tostring(looping)))
	-- The marks, by a quest mob.
	if not Ready(r) then
		r:Skip("the marks' answer: no quest mob (the wave is done)")
		return Steps.Cine(r, false)
	end
	r:Prompt("Stand still, the quest mob in view. HANDS OFF now.", nil, nil, nil, true)
	At(0.45, "the near marks answer")
	At(0.7, "the marks answer")
	At(2.6, "the marks while it's lit")
	-- (Bigger while it's lit.)
	local list = Marks()
	local big, done = 0, 0
	local answers = ns.QuestSenseAnswers()
	for _, mark in ipairs(list) do
		local art = ns.QuestMarkArt(mark[1])
		if mark[2] ~= "target" then
			done = done + 1
			if answers[mark[1]] and art and art.senseScale == 1.25 then big = big + 1 end
		end
	end
	r:Verdict(done > 0 and big == done, ("while it's lit: %d of %d marks answered and stay bigger"):format(big, done))
	ns.StopQuestSense()
	r:Sleep(2)
	local left = 0
	for _, mark in ipairs(Marks()) do
		local art = ns.QuestMarkArt(mark[1])
		if art and (art.senseScale or 1) ~= 1 then left = left + 1 end
	end
	r:Verdict(left == 0, ("over: marks still big %d"):format(left))
	Steps.Cine(r, false)
end

-- The dialogue's looks in the page's picture.
local function SheetStep(r)
	AsNew(r, true)
	r:Set("questTalk", true) -- (off for a new player, its row not there)
	ns.BumpSettings()
	local P = Open(r)
	if not P then return end
	P.Open(P.rows.dialogue, true)
	for _, look in ipairs({ "parchment", "bubble", "dark", "none" }) do
		r:Set("questTalkStyle", look)
		ns.BumpSettings()
		if ns.lowHealthKit then ns.lowHealthKit.Refresh() end
		r:Shot("the picture, " .. look, { behind = SettingsPanel })
	end
	ns.TestKit.CloseSettings()
end

-- The real dialogue, on one quest left open: every look and side, by itself.
local function TalkStep(r)
	AsNew(r, true)
	r:Set("questTalk", true) -- (off for a new player)
	ns.BumpSettings()
	ns.TestKit.CloseSettings()
	local bubble, panel
	local function Up()
		bubble, panel = _G.CinematicQuestTalkBubble, _G.CinematicQuestTalkPanel
		return ns.QuestTalkActive() and panel and ns.Flag(panel:IsShown()) == true
	end
	local GIVE_UP = "Can't do it"
	local function Quest() return Up() and _G.QuestFrameDetailPanel and ns.Flag(_G.QuestFrameDetailPanel:IsVisible()) == true end
	local _, answer = r:WaitFor("Talk to someone who has a quest for you.", { buttons = { GIVE_UP }, check = Up })
	if answer == GIVE_UP then return r:Skip("no quest giver") end
	r:Sleep(0.6)
	if Up() and not Quest() then
		r:Shot("the talk list", { behind = { bubble, panel } })
		_, answer = r:WaitFor("Click one of their new quests, and leave it open.", { buttons = { GIVE_UP }, check = Quest })
		if answer == GIVE_UP then return r:Skip("no quest opened") end
		r:Sleep(0.6)
	end
	local function Look(style, side, name, world)
		r:Set("questTalkStyle", style)
		r:Set("questTalkCardSide", side)
		ns.BumpSettings()
		ns.RefreshQuestTalkStyle()
		r:Sleep(0.4)
		if not Up() then r:Fail(name .. ": the talk closed") return false end
		local paper = style == "parchment"
		local own = bubble.sheet and ns.Flag(bubble.sheet:IsShown()) == true
		local cards = panel.sheet and ns.Flag(panel.sheet:IsShown()) == true or false
		r:Verdict(own == paper and cards == (paper and side ~= "below"), ("%s: sheets: words %s, card %s"):format(name, tostring(own), tostring(cards)))
		local gap = Steps.Gap(bubble:GetBottom(), panel:GetTop())
		if side == "below" then
			local want = paper and 0 or 12
			r:Verdict(gap ~= nil and math.abs(gap - want) < 1, ("%s: gap %s, wants %d"):format(name, Steps.Show(gap), want))
		end
		local low = Steps.Num(panel:GetBottom())
		r:Verdict(low ~= nil and low > -1, ("%s: its bottom on the screen, %s"):format(name, Steps.Show(low)))
		-- (Off parchment, its texts are their fonts' own again: the brown and the missing shadow stayed, run q4d46.)
		local link, _, drop = panel.full:GetFontString(), bubble.title:GetShadowOffset()
		local _, fonts = _G.QuestTitleFont:GetShadowOffset()
		local red, _, blue = link:GetTextColor()
		r:Verdict(Steps.Num(drop) == (paper and 0 or fonts) and (red - blue > 0.05) == paper,
			("%s: heading's shadow %s (font's %s), the link's red %s, blue %s"):format(name, Steps.Show(drop), Steps.Show(fonts), Steps.Show(red), Steps.Show(blue)))
		r:Shot(name, not world and { behind = { bubble, panel } } or nil)
		return true
	end
	if not Look("parchment", "below", "parchment, over the world", true) then return end
	r:Log(("title font %s, name %s, sheet %s x %s"):format(Steps.Show((select(2, bubble.title:GetFont()))),
		Steps.Show((select(2, bubble.name:GetFont()))), Steps.Show(bubble.sheet:GetWidth()), Steps.Show(bubble.sheet:GetHeight())))
	-- (Seen on Forever; retail hasn't had its run yet.)
	if not ns.isRetail and r:Proven("a page turned, the card beside and apart: run q4d46") then
		Look("dark", "below", "dark")
		Look("none", "below", "none", true)
		Look("parchment", "below", "parchment again")
		return
	end
	-- (A low bubble, so a short quest has pages too.)
	r:Set("questTalkLines", 2)
	ns.BumpSettings()
	ns.RefreshQuestTalkStyle()
	r:Sleep(0.4)
	local tall = Steps.Num(bubble.sheet:GetHeight())
	if (bubble.count:GetText() or "") ~= "" then
		bubble:GetScript("OnClick")(bubble, "LeftButton")
		r:Verdict(Steps.Num(bubble.sheet:GetHeight()) == tall, "a page turned: the same size")
		r:Shot("parchment, page 2", { behind = { bubble, panel } })
	else
		r:Skip("one page only: turning not seen")
	end
	r:Set("questTalkLines", ns.DEFAULTS.questTalkLines)
	ns.BumpSettings()
	Look("parchment", "right", "parchment, the card beside it")
	Look("parchment", "separate", "parchment, the card apart", true)
	Look("bubble", "below", "chat bubble")
	Look("dark", "below", "dark")
	Look("none", "below", "none")
	Look("parchment", "below", "parchment again")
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
		if kindsWas and kindsWas[1] and ns.chardb then
			-- (Yours again, and what the run learned kept: it's true.)
			local now = ns.chardb.questObjectKinds or {}
			for questID, kinds in pairs(kindsWas[1]) do now[questID] = now[questID] or kinds end
			ns.chardb.questObjectKinds = now
		end
		kindsWas = nil
		for _, frame in ipairs(shown) do frame:Hide() end
		wipe(shown)
	end,
	steps = {
		{ key = "page", title = "the page, as a new player", handsOff = true,
			proven = "questpage run 10 (qc62a): Marks alone for a new player, the kept rows back once on, nothing cut or covered", run = function(r)
			r:Verdict(CinematicDB.questPageV1 == true, "the update of old saves ran")
			local yours = {}
			for _, key in ipairs({ "questVision", "questMarkLook", "questMarkStyle", "questMobsMark", "questObjectGlow", "questObjectLook",
				"questSense", "questItemButton", "questTalk", "handlePlates" }) do yours[#yours + 1] = key .. "=" .. tostring(ns.db[key]) end
			r:Log("yours after it: " .. table.concat(yours, " "))
			AsNew(r, false)
			wipe(ns.questRowsSeen) -- (yours: a row you turned off since the last reload)
			local P = Open(r)
			if not P then return end
			r:Shot("the page off", { behind = SettingsPanel })
			r:Set("questVision", true)
			ns.BumpSettings()
			if ns.lowHealthKit then ns.lowHealthKit.Refresh() end
			r:Sleep(1)
			r:Verdict((Steps.Num(P.pictureFrame:GetEffectiveAlpha()) or 0) > 0.9, "the page is seen, no off card over it")
			-- (A new player's: Marks alone. The three kept features have a row only for who has them on.)
			local kept = {}
			for id, key in pairs(KEPT) do if ns.db[key] ~= false or P.rows[id]:IsShown() then kept[#kept + 1] = id end end
			r:Verdict(ns.db.questMobsMark == true and P.rows.marks:IsShown() and #kept == 0,
				"a new player sees Marks alone, on " .. table.concat(kept, ", "))
			r:Shot("the page on, a new player's", { behind = SettingsPanel })
			for _, at in ipairs({ 2.5, 6.5, 9 }) do
				P.alive:Hide()
				P.story.Draw(at, nil, true, at)
				r:Shot(("a new player's picture at %.1f s"):format(at), { behind = SettingsPanel })
			end
			P.story.Draw(nil, nil, true)
			for _, key in pairs(KEPT) do r:Set(key, true) end
			ns.BumpSettings()
			if ns.lowHealthKit then ns.lowHealthKit.Refresh() end
			local missing = {}
			for id in pairs(KEPT) do if not P.rows[id]:IsShown() then missing[#missing + 1] = id end end
			r:Verdict(#missing == 0, "on already: their rows are there " .. table.concat(missing, ", "))
			r:Shot("the page, all of it on", { behind = SettingsPanel })
			for _, id in ipairs(ROWS) do if P.rows[id] and P.rows[id]:IsShown() then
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
			end end
			-- (The story at its moments, held still.)
			for _, at in ipairs({ 2.5, 4.8, 7.5, 11 }) do
				P.alive:Hide()
				P.story.Draw(at, nil, true, at)
				r:Shot(("the picture at %.1f s"):format(at), { behind = SettingsPanel })
			end
			P.story.Draw(nil, nil, true)
			wipe(ns.questRowsSeen)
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
		{ key = "two", title = "a mob with two objectives",
			proven = "questpage run 12 (q9bd2): both halves drawn, a Southsea Freebooter's each at its own count", run = function(r)
			AsNew(r, true)
			r:Prompt("The split rim drawn. HANDS OFF.", nil, nil, nil, true)
			local panel = Panel()
			shown[#shown + 1] = panel
			for i, spec in ipairs({ { 0.3 }, { 0, 0 }, { 0, 0.3 }, { 0.5, 0.3 }, { 0.9, 0.1 }, { 0.02, 0.98 }, { 1, 1 } }) do
				for line, big in ipairs({ 3, 1 }) do
					local holder = CreateFrame("Frame", nil, panel)
					local size = 28 * big
					holder:SetSize(size, size)
					holder:SetPoint("CENTER", panel, "TOPLEFT", 50 + (i - 1) * 90, line == 1 and -70 or -160)
					local texture = holder:CreateTexture(nil, "OVERLAY")
					texture:SetAllPoints()
					ns.PaintQuestLook(texture, "medal", "enemy", size, i % 2 == 0 and "kill" or "loot", spec[1], spec[2])
				end
			end
			r:Sleep(0.5)
			r:Shot("left / right: 30% whole, 0/0, 0/30, 50/30, 90/10, 2/98, 100/100; three times as big, game size", { behind = panel })
			panel:Hide()
			if ns.TestKit.PlateSetupMode ~= "crowd" then
				if not Steps.Need(r, "outOfFight") then return end
				r:PlateSetup("crowd")
			end
			ns.TestKit.CloseSettings()
			if not Steps.Need(r, "questPageTwo") then return r:Skip("no mob with two objectives open") end
			r:Prompt("Stand still, the mob in view. HANDS OFF now.", nil, nil, nil, true)
			r:Sleep(1.5)
			local split, wrong = 0, {}
			for _, mark in ipairs((Marks())) do
				local goal, second = ns.QuestMobGoal(mark[2])
				local art = ns.QuestMarkArt(mark[1])
				if goal and art then
					local bars = art.bars and art.bars:IsShown() or false
					local halves = art.share == goal.share and art.share2 == (second and second.share)
						and bars == (second ~= nil)
						and (not second or not art.ring:IsShown() and not art.full:IsShown()
							and art.left:IsShown() == (goal.share > 0) and art.right:IsShown() == (second.share > 0))
					r:Log(("%s: %s %s, second %s %s"):format(Steps.Show(UnitName(mark[2])), Steps.Show(goal.key), Steps.Show(goal.share),
						Steps.Show(second and second.key), Steps.Show(second and second.share)))
					if second then split = split + 1 end
					if not halves then wrong[#wrong + 1] = Steps.Show(goal.key) end
				end
			end
			r:Verdict(split > 0, ("marks split in two: %d"):format(split))
			r:Verdict(#wrong == 0, "every rim as its mob's objectives stand " .. table.concat(wrong, ", "))
			r:Shot("a split rim in the world")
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
			if ns.questSenseParked then return end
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
		{ key = "objects", title = "a quest object, near and far", run = ObjectsStep,
			proven = "qf245: lit by the trap and from 10 yards, the light just above it, its kind learned from loot" },
		{ key = "answer", title = "Quest Sense's animation", run = AnswerStep,
			proven = "qc6a6: the wave at your feet at zoom 5, 9 and 16, a wolf's mark answered and went back, 0.023 ms a frame" },
		{ key = "sheet", title = "the dialogue's looks in the picture", handsOff = true, run = SheetStep },
		{ key = "talk", title = "a real quest giver's dialogue", run = TalkStep },
		{ key = "back", title = "the plate setup put back", handsOff = true, run = function(r)
			if not Steps.Need(r, "outOfFight") then return end
			if r:PlateSetupEnd() == nil then r:Log("no plate setup to put back") end
		end },
	},
})
