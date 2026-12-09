-- OneMoreQuest's ready recipe (Tools/addon-kit/addons/OneMoreQuest.md) and
-- /cine debug onemorequest: what the addon kit's generic test can't see of
-- our support (Support/OneMoreQuest.lua).
-- Steps:
--   0 solo     OneMoreQuest alone with Cinematic (a Reload), if Questie is in
--              too (it asks to turn Questie off) or it isn't loaded
--   1 setup    ready: its tracker up with a tracked quest; found and faded
--              by the Quest tracker row; the game's tracker hidden
--   2 opacity  hands off: its own opacity (0.5, as its setting writes it)
--              shows through with the row shown, the row still hides it,
--              and shown again it's back at 0.5, not 1
--   3 focus    hands off: "Show just that quest" (its quest focus function
--              called as the Quest tracker page's pass calls it): the other
--              quests' rows fade, that quest's stay; then all back
--   4 items    its quest item buttons: ours steps aside for an item it has
--              a button up for (only if one is up)
--   5 plates   you target a mob a quest wants (the one action): each pick of
--              the Quest marks on nameplates row; its tooltip read and shot
--   6 back     your addon list back (at the next /reload), if step 0 changed it
-- Into CinematicDB.oneMoreQuestSupportTestLog. Dev copy only.
local _, ns = ...

local ADDON = "OneMoreQuest"
local ROW_ID = "OneMoreQuest:questPlateMarks"

local function Settings()
	local db = _G.OneMoreQuestDB
	return type(db) == "table" and db or nil
end
local function Tracker() return _G.OneMoreQuestTracker end

local function Api()
	local holder = _G.OneMoreQuestAPI
	local ok, api = pcall(function() return holder.GetInterface(1, "CinematicDev") end)
	return ok and type(api) == "table" and api or nil
end

local function Tracked()
	local api = Api()
	local ok, list = pcall(function() return api.GetTrackedQuests() end)
	return ok and type(list) == "table" and list or {}
end

-- The first quest in the log (its API's list), for a tracker with nothing in it.
local function FirstLogQuest()
	local api = Api()
	local ok, list = pcall(function() return api.GetLogQuests() end)
	return ok and type(list) == "table" and list[1] or nil
end

local function Effective(frame)
	local alpha = frame:GetEffectiveAlpha()
	if issecretvalue and issecretvalue(alpha) then return nil end
	return ns.Flag(frame:IsVisible()) and alpha or 0
end

-- Its settings the recipe needs, and the value each needs.
local NEEDED = {
	{ "isShown", true },
	{ "hasAnsweredQuestie", true }, -- (no popup asking to turn Questie off)
	{ "hasAnsweredMapUtils", true },
	{ "hasAnsweredOpenMap", true },
	{ "shouldShowNameplateIcons", true },
	{ "shouldShowMapPins", true },
	{ "shouldShowMinimapPins", true },
	{ "nameplateScope", "all" },
}

-- Ready: its tracker on screen with a tracked quest in it. It shows only
-- tracked quests and hides with none (Tracker/TrackerFrame.lua:2377); its
-- fight and dungeon choices can fold or hide it.
ns.TestKit.DefineAddonReady(ADDON, {
	about = "its tracker on screen with a tracked quest; its nameplate and minimap marks on",
	ready = function()
		local db = Settings()
		if not db then return false, "its settings aren't loaded yet" end
		for _, need in ipairs(NEEDED) do
			if db[need[1]] ~= need[2] then return false, ("its %s isn't %s"):format(need[1], tostring(need[2])) end
		end
		if db.trackerInCombat == "hide" or db.trackerInDungeons == "hide" then
			return false, "its tracker is set to hide in fights or dungeons"
		end
		if not Tracker() then return false, "its tracker isn't made yet" end
		if #Tracked() == 0 then return false, "no quest tracked (is your quest log empty?)" end
		return ns.Flag(Tracker():IsShown()), "its tracker is hidden"
	end,
	make = function(r)
		local db = Settings()
		if not db then return end
		local changed = false
		for _, need in ipairs(NEEDED) do
			local key, value = need[1], need[2]
			if db[key] ~= value then
				r:Keep("omq:" .. key, db[key] == nil and "<nil>" or db[key])
				db[key] = value
				changed = true
				r:Log(("set its %s = %s"):format(key, tostring(value)))
			end
		end
		for _, key in ipairs({ "trackerInCombat", "trackerInDungeons" }) do
			if db[key] == "hide" then
				r:Keep("omq:" .. key, db[key])
				db[key] = "show"
				changed = true
				r:Log(("set its %s = show"):format(key))
			end
		end
		if #Tracked() == 0 and C_QuestLog and C_QuestLog.AddQuestWatch then
			local quest = FirstLogQuest()
			if quest then
				r:Keep("omq:trackedQuest", quest)
				pcall(C_QuestLog.AddQuestWatch, quest)
				r:Log(("tracked quest %d (the game's AddQuestWatch: it redraws its tracker)"):format(quest))
			end
		end
		-- (No public redraw: /omq twice is its tracker off and on again, each
		-- a redraw with the settings as they are now. Core/Core.lua:797.)
		if changed and SlashCmdList and SlashCmdList.ONEMOREQUEST then
			pcall(SlashCmdList.ONEMOREQUEST, "")
			pcall(SlashCmdList.ONEMOREQUEST, "")
			r:Log("redrew it (/omq twice)")
		end
		r:Sleep(1)
	end,
	putBack = function(extra)
		local said = {}
		local db = Settings()
		for key, value in pairs(extra) do
			local name = type(key) == "string" and key:match("^omq:(.+)$")
			if name and name ~= "trackedQuest" and db then
				if value == "<nil>" then value = nil end
				db[name] = value
				said[#said + 1] = name
			end
		end
		local quest = tonumber(extra["omq:trackedQuest"])
		if quest and C_QuestLog and C_QuestLog.RemoveQuestWatch then
			pcall(C_QuestLog.RemoveQuestWatch, quest)
			said[#said + 1] = ("quest %d untracked again"):format(quest)
		end
		return #said > 0 and ("OneMoreQuest put back: " .. table.concat(said, ", ")) or nil
	end,
	guide = {
		"Quest log empty? Accept any quest from an NPC with a yellow ! over its head.",
	},
})

local function ForceRow(key, state)
	ns.db.frameForce[key] = state
	if ns.db.frameForceAt then ns.db.frameForceAt[key] = state and GetTime() or nil end
	ns.RefreshFrameForce()
end

local function Fields(r, label)
	r:Fields(label, {
		trackerShown = function() return Tracker() and Tracker():IsShown() end,
		trackerAlpha = function() return Tracker() and Tracker():GetAlpha() end,
		trackerEffective = function() return Tracker() and Tracker():GetEffectiveAlpha() end,
		trackerFaded = function() return Tracker() and ns.IsFaded(Tracker()) end,
		gameTracker = function() return _G.ObjectiveTrackerFrame and _G.ObjectiveTrackerFrame:IsShown() end,
		tracked = function() return #Tracked() end,
		opacitySetting = function() return Settings() and Settings().trackerOpacity end,
	})
end

-- Its quest focus function (Support/OneMoreQuest.lua's Apply), as the Quest
-- tracker page's pass holds it.
local function FocusFn()
	for _, fn in ipairs(ns.QUEST_FOCUS_TRACKERS or {}) do
		if ns.questFocusTrackerNames and ns.questFocusTrackerNames[fn] == ADDON then return fn end
	end
end

-- Its tracker rows shown: { row, quest id or nil }.
local function Rows()
	local out = {}
	local tracker = Tracker()
	if not tracker then return out end
	for _, child in ipairs({ tracker:GetChildren() }) do
		local content = child.GetScrollChild and child:GetScrollChild()
		if content then
			for _, row in ipairs({ content:GetChildren() }) do
				if ns.Flag(row:IsShown()) then
					local entry = rawget(row, "entry")
					out[#out + 1] = { row = row, quest = type(entry) == "table" and entry.questId or nil }
				end
			end
		end
	end
	return out
end

-- Its active-quest bands: textures on the scroll child itself (Tracker/
-- TrackerFrame.lua createBand), shown ones only.
local function Bands()
	local out = {}
	local tracker = Tracker()
	if not tracker then return out end
	for _, child in ipairs({ tracker:GetChildren() }) do
		local content = child.GetScrollChild and child:GetScrollChild()
		if content then
			for _, region in ipairs({ content:GetRegions() }) do
				if ns.Flag(region:IsShown()) then out[#out + 1] = region end
			end
		end
	end
	return out
end

-- How many of those sit outside [low, high] (secret counts as wrong); the
-- first few wrong ones logged with what GetAlpha read and what we last set.
local function BandsOff(r, low, high, label)
	local off, all = 0, Bands()
	for _, band in ipairs(all) do
		local alpha = band:GetAlpha()
		if (issecretvalue and issecretvalue(alpha)) or alpha < low or alpha > high then
			off = off + 1
			if off <= 4 then
				local colorAlpha = (select(4, band:GetVertexColor()))
				r:Log(("%s: band part at %s (ours %s, color alpha %s)"):format(label, tostring(alpha),
					tostring(rawget(band, "cinematicBandAlpha")), tostring(colorAlpha)))
			end
		end
	end
	return off, #all
end

local function OurMarkShown(unit)
	local text = ns.DescribeGameIcon and ns.DescribeGameIcon(unit) or ""
	return text:match("our mark shown=(%a+)")
end

local function Holder(unit)
	local plate = C_NamePlate.GetNamePlateForUnit(unit)
	local parts = plate and ns.Reachable(plate) and rawget(plate, "oneMoreQuestParts")
	return type(parts) == "table" and parts.holder or nil
end

ns.TestKit.Define({
	name = "onemorequest",
	key = "oneMoreQuestSupportTest",
	title = "OneMoreQuest with ours",
	about = "Its tracker's own opacity under the Quest tracker row, Show just that quest on its tracker, "
		.. "our item button and quest marks stepping aside for its own",
	needs = "OneMoreQuest on, a quest in your log, a mob a quest wants nearby",
	gamepad = false,
	context = function()
		return ("OneMoreQuest up: %s, tracker: %s, tracked: %d, Questie up: %s"):format(
			tostring(ns.AddonUp(ADDON)), tostring(Tracker() ~= nil), #Tracked(), tostring(ns.AddonUp("Questie")))
	end,
	putBack = function(extra)
		ForceRow("quests", extra.questsForce ~= "<nil>" and extra.questsForce or nil)
		if extra.pick ~= nil then
			ns.db.conflictPicks = ns.db.conflictPicks or {}
			ns.db.conflictPicks[ROW_ID] = extra.pick ~= "<nil>" and extra.pick or nil
			if ns.UpdateConflictHolds then pcall(ns.UpdateConflictHolds) end
		end
		local tracker, db = Tracker(), Settings()
		if tracker and db then tracker:SetAlpha(math.max(0.2, math.min(1, tonumber(db.trackerOpacity) or 1))) end
		local fn = FocusFn()
		if fn then pcall(fn, 1, {}, nil, false) end
		return "Quest tracker row, its plate pick and its tracker's opacity as they were"
	end,
	steps = {
		{ key = "solo", title = "OneMoreQuest alone with Cinematic", run = function(r)
			if ns.AddonUp(ADDON) and not ns.AddonUp("Questie") then r:Log("OneMoreQuest loaded, Questie not") return end
			if not ns.SoloAddons then r:Fail("no /cine debug solo here (dev copy only)") return end
			if type(CinematicDB.soloAddons) == "table" then ns.SoloAddons("off", true) end
			ns.SoloAddons(ADDON, true)
			CinematicDB.oneMoreQuestTestSolo = true
			r:Log("solo for OneMoreQuest: " .. table.concat(CinematicDB.soloAddons and CinematicDB.soloAddons.keep or {}, ", "))
			r:WaitFor("Reload, for OneMoreQuest alone with Cinematic",
				{ check = function() return false end, buttons = { { kind = "reload" } } })
		end },
		{ key = "setup", title = "its tracker, faded by the Quest tracker row", run = function(r)
			if not ns.AddonUp(ADDON) then r:Fail("OneMoreQuest isn't loaded") return end
			r:Keep("questsForce", ns.db.frameForce.quests or "<nil>")
			r:AddonReady(ADDON)
			Fields(r, "at start")
			r:Verdict(Tracker() ~= nil and ns.Flag(Tracker():IsShown()), "its tracker is up")
			r:Verdict(Tracker() ~= nil and ns.IsFaded(Tracker()), "its tracker is one of the frames we fade")
			local game = _G.ObjectiveTrackerFrame
			r:Verdict(not (game and ns.Flag(game:IsShown())), "the game's tracker is hidden (it stands in)")
		end },
		{ key = "opacity", title = "its own opacity under the row (hands off)", seconds = 10, run = function(r)
			local tracker = Tracker()
			if not tracker then r:Skip("no tracker") return end
			ForceRow("quests", "show")
			-- (As its opacity setting does: SetAlpha on the tracker, TrackerFrame.lua:2316.)
			tracker:SetAlpha(0.5)
			r:Sleep(1.5)
			Fields(r, "own 0.5, row shown")
			local shown = Effective(tracker)
			r:Verdict(shown ~= nil and math.abs(shown - 0.5) < 0.08, ("its own 0.5 shows through (%s)"):format(tostring(shown)))
			ForceRow("quests", "hide")
			r:Sleep(3)
			Fields(r, "row hidden")
			local hidden = Effective(tracker)
			r:Verdict(hidden ~= nil and hidden < 0.05, ("the row hides it (%s)"):format(tostring(hidden)))
			r:Shot("its tracker hidden by the Quest tracker row", { behind = tracker })
			ForceRow("quests", "show")
			r:Sleep(3)
			local back = Effective(tracker)
			Fields(r, "row shown again")
			r:Verdict(back ~= nil and math.abs(back - 0.5) < 0.08, ("back at its own 0.5, not 1 (%s)"):format(tostring(back)))
			local db = Settings()
			tracker:SetAlpha(math.max(0.2, math.min(1, tonumber(db and db.trackerOpacity) or 1)))
		end },
		{ key = "focus", title = "Show just that quest on its tracker (hands off)", seconds = 6, run = function(r)
			local fn = FocusFn()
			r:Verdict(fn ~= nil, "its quest focus function is registered")
			local rows = Rows()
			local quest
			local quests = {}
			for _, each in ipairs(rows) do
				if each.quest then
					quests[each.quest] = true
					quest = quest or each.quest
				end
			end
			local count = 0
			for _ in pairs(quests) do count = count + 1 end
			r:Log(("%d rows shown, %d quests"):format(#rows, count))
			if not (fn and quest) then r:Skip("no quest rows on its tracker") return end
			-- (Read in the same frame: the frames' pass calls it again every
			-- tick with focus off, putting every row back (run qa040: read
			-- 0.5 s on, all 50 were back at 1).)
			local ok, found = pcall(fn, 0, { [quest] = true }, nil, true)
			r:Verdict(ok and found == true, ("it found quest %d's rows (%s)"):format(quest, tostring(found)))
			local function Wrong(othersAbove, label)
				local wrong = 0
				for _, each in ipairs(rows) do
					local alpha = each.row:GetAlpha()
					local bad
					if issecretvalue and issecretvalue(alpha) then
						bad = true
					elseif each.quest == quest then
						bad = alpha < 0.95
					else
						bad = alpha > othersAbove
					end
					if bad then
						wrong = wrong + 1
						if wrong <= 5 then
							r:Log(("%s: row of quest %s at %s"):format(label, tostring(each.quest), tostring(alpha)))
						end
					end
				end
				return wrong
			end
			local wrong = Wrong(0.05, "called")
			r:Verdict(wrong == 0, ("called: quest %d's rows stay, every other row faded (%d wrong)"):format(quest, wrong))
			-- (A faded row hidden meanwhile, as OneMoreQuest's pool hides a done
			-- quest's spare row (here by the test: Hide on its real row), then the
			-- focus ends: shown again for a quest, it's at full, not dim. Fix card
			-- Tools/audits/2026-12-09-omq-hidden-rows.md; ledger
			-- Tools/tests/onemorequest.md Q1.)
			local spare
			for _, each in ipairs(rows) do
				if each.quest ~= quest and each.row:IsShown() then spare = each.row break end
			end
			if spare then
				local before = spare:GetAlpha()
				spare:Hide()
				pcall(fn, 1, { [quest] = true }, nil, false)
				spare:Show()
				local after = spare:GetAlpha()
				r:Log(("a faded row hidden mid-focus: alpha %s before, %s shown again after the focus"):format(
					tostring(before), tostring(after)))
				r:Verdict(not (issecretvalue and issecretvalue(after)) and after >= 0.95,
					"a row hidden while faded comes back at full once the focus ends")
			else
				r:Skip("no row of another quest to hide: the hidden-row check left out")
				pcall(fn, 1, { [quest] = true }, nil, false)
			end

			-- The real thing: CineMode on, the quest revealed as its progress
			-- would (Frames.lua's Reveal), the frames' pass doing the rest.
			ForceRow("quests", nil)
			r:Set("questRevealOnProgress", true)
			r:Set("questRevealOnlyThat", true)
			r:Set("questRevealCollapse", false)
			r.cineAllowed = true
			if ns.IsCineModeOn and not ns.IsCineModeOn() and Cinematic_ToggleCineMode then
				pcall(Cinematic_ToggleCineMode)
			end
			r:Sleep(3)
			Fields(r, "CineMode on, before the reveal")
			ns.TestQuestReveal(quest)
			r:Sleep(2.5)
			Fields(r, "quest " .. quest .. " revealed")
			local tracker = Effective(Tracker())
			r:Verdict(tracker ~= nil and tracker > 0.5, ("the reveal brought its tracker up (%s)"):format(tostring(tracker)))
			wrong = Wrong(0.5, "revealed")
			r:Verdict(wrong == 0, ("revealed: quest %d's rows up, the others fading (%d wrong)"):format(quest, wrong))
			-- (Run q9b3b's shot: its band stayed up as an empty box.)
			local off, all = BandsOff(r, 0, 0.5, "revealed")
			r:Verdict(off == 0, ("revealed: its active-quest band parts fade too (%d of %d up)"):format(off, all))
			r:Shot("its tracker showing just one quest (CineMode)", { behind = Tracker() })
			if ns.IsCineModeOn and ns.IsCineModeOn() and Cinematic_ToggleCineMode then
				pcall(Cinematic_ToggleCineMode)
			end
			r.cineAllowed = false
			r:Sleep(2)
			local still = 0
			for _, each in ipairs(rows) do
				local alpha = each.row:GetAlpha()
				if issecretvalue and issecretvalue(alpha) or alpha < 0.95 then still = still + 1 end
			end
			r:Verdict(still == 0, ("CineMode off: every row back at full (%d not)"):format(still))
			-- (Run q865f: 16 of 19 short of full here, FadeRelative's read-back.)
			local bandsOff, bandsAll = BandsOff(r, 0.95, 1.01, "CineMode off")
			r:Verdict(bandsOff == 0, ("CineMode off: its band parts back at full (%d of %d not)"):format(bandsOff, bandsAll))
		end },
		{ key = "items", title = "its quest item buttons and ours", run = function(r)
			local up = 0
			for i = 1, 40 do
				local button = _G["OneMoreQuestItemButton" .. i]
				if not button then break end
				local item = rawget(button, "item")
				if ns.Flag(button:IsVisible()) and type(item) == "table" and item.itemId then
					up = up + 1
					r:Verdict(ns.OneMoreQuestItemButton(item.itemId) == true,
						("its button %d for item %d counts as up"):format(i, item.itemId))
					r:Verdict(ns.IsFaded(button), ("its button %d is one of the frames we fade"):format(i))
					local ours = _G.CinematicQuestItemButton
					local same = ours and ns.Flag(ours:IsShown()) and ours:GetAttribute("item")
					r:Log(("our button: shown %s, item %s"):format(tostring(ours and ours:IsShown()), tostring(same)))
				end
			end
			if up == 0 then r:Log("no item button of its up (no tracked quest with an item): nothing to check") end
		end },
		{ key = "plates", title = "quest marks on nameplates, each pick", seconds = 60, run = function(r)
			local function Wanted()
				local ok, plate = pcall(C_NamePlate.GetNamePlateForUnit, "target")
				return ok and plate ~= nil and ns.OneMoreQuestObjectiveMob("target")
			end
			if not Wanted() then
				r:WaitFor("Target a mob one of your quests still needs (its nameplate on screen)",
					{ check = Wanted, seconds = 50 })
			end
			if not Wanted() then r:Skip("no wanted mob targeted") return end
			r:Set("questVision", true)
			ns.db.conflictPicks = ns.db.conflictPicks or {}
			r:Keep("pick", ns.db.conflictPicks[ROW_ID] or "<nil>")
			for _, pick in ipairs({ "theirs", "ours", "both" }) do
				ns.db.conflictPicks[ROW_ID] = pick
				pcall(ns.UpdateConflictHolds)
				r:Sleep(2.5) -- (our marks are looked at again every 0.5 s)
				local holder = Holder("target")
				local holderAlpha = holder and holder:GetAlpha()
				local marks = ns.OneMoreQuestMarks("target")
				r:Log(("%s: its lines shown %s alpha %s, ours steps aside %s, our mark shown %s"):format(pick,
					tostring(holder and holder:IsShown()), tostring(holderAlpha), tostring(marks),
					tostring(OurMarkShown("target"))))
				if pick == "theirs" then
					r:Verdict(marks == true, "theirs: ours steps aside on this mob")
					r:Verdict(OurMarkShown("target") ~= "true", "theirs: our mark isn't shown on it")
				elseif pick == "ours" then
					r:Verdict(marks == false, "ours: ours doesn't step aside")
					r:Verdict(holder ~= nil and holderAlpha ~= nil and holderAlpha < 0.05, "ours: its lines held hidden")
				else
					r:Verdict(marks == false and holder ~= nil and (holderAlpha or 0) > 0.95, "both: each shows its own")
				end
				r:Shot("quest marks, pick " .. pick)
			end
			-- Its tooltip lines on that mob (its own lines in place of the
			-- game's: "[31] Northfold Manor", "  1/6 ... slain", run qa040),
			-- with the Tooltips page's Quest lines unticked in both columns:
			-- taken out as the game's are. Its quests' titles from its API.
			r:Set("handleTooltips", true)
			r:Set("tooltipFullAfter", 30)
			r:Set("tooltipShowQuestFirst", false)
			r:Set("tooltipShowQuestLater", false)
			local titles = {}
			local api = Api()
			local guid = UnitGUID("target")
			-- (One value: the fields after it went to tonumber as its base, run q9b3b.)
			local id = guid and tonumber((select(6, strsplit("-", guid))))
			local okWants, wants = pcall(function() return api.GetCreatureWants(id) end)
			for _, want in ipairs(okWants and type(wants) == "table" and wants or {}) do
				local okQuest, quest = pcall(function() return api.GetQuest(want.questId) end)
				if okQuest and type(quest) == "table" and quest.title then titles[#titles + 1] = quest.title end
			end
			r:Log("its quests for the mob: " .. table.concat(titles, ", "))
			GameTooltip:SetOwner(UIParent, "ANCHOR_CURSOR")
			GameTooltip:SetUnit("target")
			r:Sleep(1)
			local left = 0
			for i = 1, GameTooltip:NumLines() do
				local line = _G["GameTooltipTextLeft" .. i]
				local text = line and line:GetText()
				local shown = line and ns.Flag(line:IsShown())
				r:Log(("tooltip line %d: %s (shown %s)"):format(i, tostring(text), tostring(shown)))
				if shown and type(text) == "string" and not (issecretvalue and issecretvalue(text)) then
					local quest = text:find("^  %S") ~= nil
					for _, title in ipairs(titles) do
						if text:find(title, 1, true) then quest = true end
					end
					if quest then left = left + 1 end
				end
			end
			r:Verdict(#titles > 0 and left == 0, ("Quest lines unticked: none of its quest lines left (%d left)"):format(left))
			r:Shot("its tooltip, Quest lines unticked", { behind = GameTooltip })
			GameTooltip:Hide()
		end },
		{ key = "back", title = "your addon list back", run = function(r)
			ForceRow("quests", nil)
			if not CinematicDB.oneMoreQuestTestSolo then r:Log("addon list left as it was") return end
			CinematicDB.oneMoreQuestTestSolo = nil
			ns.SoloAddons("off", true)
			-- (No Reload button here: one after the last step left the run
			-- with nothing to pick up, and the test queue called it cut off
			-- (qa040). The DONE box's /reload, or the queue's own, brings
			-- your addons back.)
			r:Log("addon list put back: it takes at the next /reload")
		end },
	},
})
