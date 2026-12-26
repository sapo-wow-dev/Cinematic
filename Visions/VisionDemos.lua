-- The Visions list's demos that had none (its rows' eyes, UI/OverviewPage.lua; 2026-12-26): Range, Quest and Craft Vision.
-- The first two need an enemy or a quest nearby, so theirs is a card in the middle of the screen: the picture of their own
-- page (Visions/RangeStage.lua, Visions/QuestPage.lua), drawn by the live looks' code with your settings. Craft Vision's
-- is the real thing over the world: a sample craft of each profession you know, three at most, named on the notice.
-- Turned off, or with nothing picked to show, each still plays: Range Vision's switch is on meanwhile (ShowMe.lua's
-- switches, back after, a /reload in the middle too), Quest Vision's story is drawn with its marks on, nothing saved.
-- And the list's own for two that showed too little: Vitals Vision (one quick flash) and Card Vision (one card). The
-- welcome window keeps the short ones (ShowMe.lua's vitals and cards).
--
-- Cost: nothing till an eye is clicked. A card is made at its first play and kept. While one plays: one update a frame,
-- and what the page's own picture costs (Quest 0.025 ms), or a real craft's.
local _, ns = ...

ns.Module("visions", function() -- (only with Visions loaded, Modules.lua)
if not ns.ShowMeAdd then return end

local player = CreateFrame("Frame")
local playing -- { key, startAt, seconds, draw = fn(t) giving true to end it, stop, card, hold }
local function Stop()
	local was = playing
	if not was then return end
	playing = nil
	ns.SetOnUpdate(player, nil)
	player:UnregisterEvent("PLAYER_REGEN_DISABLED")
	if was.card then was.card:Hide() end
	if was.stop then was.stop() end
end
local function Update()
	local run = playing
	if not run then return end
	local t = run.hold or GetTime() - run.startAt
	if t >= run.seconds or run.draw(t) then Stop() end
end
-- (A fight: it ends before the lock, the Settings window with it.)
player:SetScript("OnEvent", function() if playing then ns.StopShowMe() end end)
local function Play(run)
	Stop()
	run.startAt = GetTime()
	playing = run
	player:RegisterEvent("PLAYER_REGEN_DISABLED")
	ns.SetOnUpdate(player, Update, Stop)
end
function ns.VisionDemoNow() return playing end -- (the tests'; its hold: held that many seconds in, for a shot)

-- def: { seconds, begin = fn() giving the run, switches, sets }
local function Add(key, def)
	ns.ShowMeAdd(key, { fade = true, seconds = function() return def.seconds() + 0.5 end, switches = def.switches, sets = def.sets,
		start = function()
			local run = def.begin()
			run.key, run.seconds = key, def.seconds()
			Play(run)
		end,
		running = function() return playing ~= nil and playing.key == key end,
		stop = Stop })
end

-- A page's picture as a card on the screen. Not UIParent's child: CineMode fades that.
local MOST, SHARE = 1.5, 0.7 -- (its size over the page's, and how much of the screen's width it may take)
local function Card(how)
	local card = ns.PictureFrame(nil, how)
	card:SetFrameStrata("DIALOG")
	card:SetPoint("CENTER", ns.ScreenFrame(), "CENTER", 0, 0)
	-- (To be watched: nothing on it to drag or point at.)
	local cover = CreateFrame("Frame", nil, card)
	cover:SetAllPoints()
	cover:SetFrameLevel(card.fx:GetFrameLevel() + 60)
	cover:EnableMouse(true)
	card:Hide()
	return card
end
local function ShowCard(card)
	local ui = UIParent:GetEffectiveScale()
	card:SetScale(ui * math.min(MOST, UIParent:GetWidth() * SHARE / card.width))
	card:Show()
end

-- Range Vision: an enemy walks in to you and back out -----------------------------------------------------------------
if ns.MakeRangeStage and ns.PictureFrame then
	local card, stage
	Add("range", { seconds = function() return 13 end, -- (the stage's walk)
		switches = { "handleRangeHint", "tabOn:" .. ns.RANGE_ALERTS_TABS .. ":1" },
		-- (No look picked anywhere: the one it starts with.)
		sets = function()
			for _, slot in ipairs(ns.RANGE_ALL_PLACES) do
				if ns.RangePlaceOn(slot, true) then return {} end
			end
			return { rangeLookYou = ns.DEFAULTS.rangeLookYou, rangePlaceWhenYou = "out", [ns.RANGE_OFF_KEY.You] = false }
		end,
		begin = function()
			card = card or Card({ height = 140, made = function(picture) stage = ns.MakeRangeStage(picture, {}) end })
			ShowCard(card)
			stage.Changed()
			stage.Walk()
			return { card = card, stage = stage, draw = function() return not stage.Walking() end,
				stop = function() stage.Walk(true) end }
		end })
end

-- Quest Vision: its page's short quest ---------------------------------------------------------------------------------
if ns.QuestStory and ns.PictureFrame then
	local card, story, settings
	-- (Yours; with neither the marks nor the objects on, the marks as they start.)
	local function Settings()
		local db = ns.GetDB()
		local marks = db.questMobsMark and db.questMarkLook ~= "none"
			and not (db.questSenseOnly and db.questSense and not ns.questSenseParked)
		if marks or db.questObjectGlow then return db end
		return setmetatable({ questMobsMark = true, questSenseOnly = false,
			questMarkLook = db.questMarkLook ~= "none" and db.questMarkLook or ns.DEFAULTS.questMarkLook }, { __index = db })
	end
	Add("quest", { seconds = function() return ns.QuestStory.Seconds(ns.GetDB()) end,
		begin = function()
			settings = Settings()
			card = card or Card({ height = ns.QuestStory.height, scene = ns.QuestStory.scene,
				made = function(picture) story = ns.QuestStory.Make(picture, function() return settings end) end })
			ShowCard(card)
			story.Words(true)
			story.Draw(0, nil, true, 0)
			return { card = card, story = story, draw = function(t) story.Draw(t, nil, true, t) end }
		end })
end

-- Craft Vision: a craft of each profession you know --------------------------------------------------------------------
if ns.CraftVisionDemo then
	local CRAFT, FINISH, MOST_LOOKS = 2, 3, 3 -- seconds of craft, and of its finish (a sample epic's)
	local ANY = { "blacksmithing", "enchanting", "alchemy" } -- (none learned)
	local function Steps()
		local learned, list = ns.CraftVisionLearned() or {}, {}
		for _, look in ipairs(ns.CRAFT_VISION_LOOKS) do
			-- (Smelting plays Blacksmithing's: a miner who is no blacksmith sees it named Mining, as on the page.)
			local mining = look == "blacksmithing" and not learned[look] and learned.mining
			if (learned[look] or mining) and ns.CraftVisionHas(look) and #list < MOST_LOOKS then
				list[#list + 1] = { look = look, name = mining or ns.L[ns.CRAFT_VISION_NAMES[look]] }
			end
		end
		if #list == 0 then
			for i, look in ipairs(ANY) do list[i] = { look = look, name = ns.L[ns.CRAFT_VISION_NAMES[look]] } end
		end
		return list
	end
	local steps
	ns.DemoSteps.craft = function()
		steps = steps or Steps()
		return steps
	end
	Add("craft", { seconds = function()
			steps = Steps() -- (a profession learned since)
			return #steps * (CRAFT + FINISH)
		end,
		begin = function()
			local at = 0
			return { draw = function(t)
				local index = math.floor(t / (CRAFT + FINISH)) + 1
				if index == at or not steps[index] then return end
				at = index
				ns.CraftVisionDemo(steps[index].look, CRAFT, true)
				ns.DemoNoticeStep(index, "")
			end, stop = ns.CraftVisionStop }
		end })
end

-- Vitals Vision: your health falling from full, said on the notice as it does -----------------------------------------
-- (Its quick look, LowHealth.lua's FlashVitals, slower: from 70% in 1.4 s, the edges were in before you'd seen them come.)
if ns.FlashVitals and ns.VitalsTestShare then
	local FALL, LOW = 5, 2.5 -- seconds it falls, and is held low
	ns.DemoSteps.vitalsFall = function() return { { name = ns.L["Health"] } }, 44 end
	Add("vitalsFall", { seconds = function() return FALL + LOW end, switches = { "lowHealth", "lowHealthEdges" },
		begin = function()
			ns.FlashVitals(LOW, 1, FALL)
			local said
			return { draw = function()
				local share = ns.VitalsTestShare()
				local percent = share and math.floor(share * 100 + 0.5)
				if percent and percent ~= said then -- (a hit: 7 a play)
					said = percent
					ns.DemoNoticeStep(1, ns.L["%d%%"]:format(percent))
				end
			end, stop = ns.StopVitalsFlash }
		end })
end

-- Card Vision: three of its cards in turn, each as your page has it ---------------------------------------------------
if ns.Cards and ns.CardSample and ns.CardLook then
	local MOMENTS = { { id = "zone", name = "Zone" }, { id = "levelUp", name = "Level up" }, { id = "combatIn", name = "Entering combat" } }
	local HOLD_MOST, GAP = 3.5, 1.5 -- seconds a card is held at most, and for it to come and go
	local starts, total = {}, 0
	local function Time()
		total = 0
		for i, moment in ipairs(MOMENTS) do
			starts[i] = total
			total = total + math.min(tonumber(ns.CardLook(moment.id).combatHoldIn) or 3, HOLD_MOST) + GAP
		end
		return total
	end
	ns.DemoLow.cardMoments = true
	ns.DemoSteps.cardMoments = function()
		local list = {}
		for i, moment in ipairs(MOMENTS) do list[i] = { name = ns.L[moment.name] } end
		return list
	end
	Add("cardMoments", { seconds = Time,
		begin = function()
			local at = 0
			return { draw = function(t)
				local nextAt = starts[at + 1]
				if not nextAt or t < nextAt then return end
				if at > 0 then ns.Cards.Cut(MOMENTS[at].id) end
				at = at + 1
				ns.Cards.Fire(MOMENTS[at].id, ns.CardSample(MOMENTS[at].id), true)
				ns.DemoNoticeStep(at, "")
			end, stop = function()
				if at > 0 then ns.Cards.Cut(MOMENTS[at].id) end
			end }
		end })
end

end) -- (ns.Module "visions")
