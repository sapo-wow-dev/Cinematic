-- Cinematic: OneMoreQuest, a quest helper for WoW Forever built on QuestieDB.
-- Its tracker (OneMoreQuestTracker) stands in for the game's quest tracker,
-- which it hides: it and its quest item buttons fade with the Quest tracker
-- row, as the game's would. Both set their own alpha from its opacity
-- setting (written only as that changes), so they're hooked: faded, they're
-- ours times its own. Everything else of its on screen rides on something
-- we already fade: its tracker's parts (header, filter band, resize frame,
-- gamepad prompts) are the tracker's children, its minimap marks and its
-- copy of the player arrow the Minimap's, its nameplate lines the plate's.
-- Its windows (the quest log beside the map, its diagram, hint ladder,
-- report, gamepad menu) are opened by the player: left alone.
--
-- With ours:
-- - Quest marks on nameplates: its lines say what your quests want of a mob,
--   as our Quest Vision mark does. The Addon Conflicts page picks: its
--   (ours steps aside on the mobs it marks: ns.OneMoreQuestMarks, asked by
--   PlateParts), ours (its lines held hidden) or both.
-- - Our quest item button steps aside for an item it has a button up for
--   (ns.OneMoreQuestItemButton), as for Questie's.
-- - The Tooltips page's No wait for quest mobs counts the mobs it knows a
--   quest still wants (ns.OneMoreQuestObjectiveMob), drops included.
-- - The Quest Tracker page's "Show just that quest": the other quests' rows
--   of its tracker fade (ns.AddQuestFocusTracker). Close the gaps doesn't
--   move them: it keeps each row's place as it last set it and wouldn't
--   set it again.
--
-- What's read (OneMoreQuest 0.21.0, read 2026-12-07): its public API
-- (OneMoreQuestAPI.GetInterface(1): GetCreatureWants, On), its settings in
-- OneMoreQuestDB (nameplate lines on, which plates), its item buttons'
-- .item.itemId, its tracker rows' .entry.questId and each plate's
-- .oneMoreQuestParts.holder. Every read is guarded: an unknown shape counts
-- as nothing. Nothing of its is copied.
local _, ns = ...
local _, _, C_Timer = ns.TimedFile("Support/OneMoreQuest.lua")
local L = ns.L

local ADDON = "OneMoreQuest"

-- Advanced Frames page (no columns: it follows the Quest tracker row).
table.insert(ns.ADDON_NOTES, {
	addon = ADDON, label = ADDON,
	works = L["Follows the Objective tracker row"],
	about = L["OneMoreQuest's tracker and quest item buttons fade with the Objective tracker row."],
})

local function Settings()
	local db = _G.OneMoreQuestDB
	return type(db) == "table" and db or nil
end

-- Its API, asked for once (nil till it's loaded).
local api
local function Api()
	if api == nil then
		local holder = _G.OneMoreQuestAPI
		local ok, got = pcall(function() return holder.GetInterface(1, "Cinematic") end)
		api = ok and type(got) == "table" and got or false
	end
	return api or nil
end

-- What its quests want of a mob, by the mob's GUID: true while a quest it
-- knows still wants it (a kill or a drop), as its nameplate shows it. Kept
-- till its quests change (its QUESTS_CHANGED) and for no more than
-- WANTS_FOR seconds (its spoiler choices can change what it tells), so a
-- plate's or tooltip's ask is one lookup.
local WANTS_FOR = 10
local wanted, wantedAt, wantedCount = {}, 0, 0
local function ForgetWants()
	wipe(wanted)
	wantedCount = 0
end

local function Wanted(unit)
	local okGuid, guid = pcall(UnitGUID, unit)
	if not okGuid or type(guid) ~= "string" or (issecretvalue and issecretvalue(guid)) then
		return false
	end
	local now = GetTime()
	if now - wantedAt > WANTS_FOR or wantedCount > 300 then
		ForgetWants()
		wantedAt = now
	end
	local known = wanted[guid]
	if known ~= nil then return known end
	local yes = false
	local interface = Api()
	local kind, _, _, _, _, id = strsplit("-", guid)
	if interface and (kind == "Creature" or kind == "Vehicle") then
		local ok, wants = pcall(interface.GetCreatureWants, tonumber(id))
		yes = ok and type(wants) == "table" and wants[1] ~= nil
	end
	wanted[guid] = yes
	wantedCount = wantedCount + 1
	return yes
end

-- Whether a mob is one a quest it knows still wants (the Tooltips page's No
-- wait for quest mobs). Its nameplate setting doesn't count: it knows either way.
function ns.OneMoreQuestObjectiveMob(unit)
	return unit ~= nil and Wanted(unit)
end

-- Its nameplate lines on, and this plate among the ones its choice shows
-- (every plate, your target and the one under the mouse, or your target).
local function LinesOn()
	local db = Settings()
	return db ~= nil and db.shouldShowNameplateIcons ~= false
end
local function PlateChosen(unit)
	local db = Settings()
	local scope = db and db.nameplateScope
	if scope ~= "target" and scope ~= "mouse" then return true end
	local okTarget, isTarget = pcall(UnitIsUnit, unit, "target")
	if okTarget and isTarget == true then return true end
	if scope ~= "mouse" then return false end
	local okMouse, isMouse = pcall(UnitIsUnit, unit, "mouseover")
	return okMouse and isMouse == true
end

-- Quest marks on nameplates: the Addon Conflicts row. Theirs (to start with):
-- ours steps aside on each mob its lines are on. Ours: its lines held hidden
-- (every plate's holder of its, kept in one list). Both: each shows its own.
-- (Listed once it has loaded, as the other addons' rows are.)
local holders = {}
local row
local function AddPlateMarksRow()
	row = ns.AddConflict({
		key = "questPlateMarks", addon = ADDON, label = "Quest marks on nameplates", group = "quest",
		about = "What your quests want of a mob, on its nameplate: Quest Vision's quest mark, or " ..
			"OneMoreQuest's quest lines",
		theirs = function() return LinesOn() end,
		ours = function() return ns.Setting("questVision") and true or false end,
		-- (Asked twice a second, only while Ours is picked: Conflicts.lua.)
		hide = function()
			wipe(holders)
			for _, plate in ipairs(C_NamePlate and C_NamePlate.GetNamePlates and C_NamePlate.GetNamePlates() or {}) do
				local parts = ns.Reachable(plate) and rawget(plate, "oneMoreQuestParts")
				local holder = type(parts) == "table" and parts.holder
				if type(holder) == "table" and holder.SetAlpha then holders[#holders + 1] = holder end
			end
			return holders
		end,
	})
end

-- Whether our quest mark steps aside on this unit's plate: its lines win
-- (the row's pick theirs), they're on, they show on this plate, and it has
-- a quest that wants the mob. Unreadable counts as no.
function ns.OneMoreQuestMarks(unit)
	if not (unit and row) or ns.ConflictPick(row) ~= "theirs" or not LinesOn() then return false end
	local okDead, dead = pcall(UnitIsDead, unit)
	if okDead and dead == true then return false end
	return PlateChosen(unit) and Wanted(unit)
end

-- Whether it has a quest item button up for the item (its buttons are made
-- as needed, numbered from 1, each with the item it's for). Never with
-- questItemFade unticked.
function ns.OneMoreQuestItemButton(itemID)
	if not ns.QuestVisionSetting("questItemFade") then return false end
	for i = 1, 40 do
		local button = _G["OneMoreQuestItemButton" .. i]
		if not button then break end
		local item = rawget(button, "item")
		if type(item) == "table" and item.itemId == itemID and ns.Flag(button:IsVisible()) then
			return true
		end
	end
	return false
end

-- "Show just that quest" on its tracker: its rows are pooled Buttons in the
-- scroll child of its scroll frame, each quest's (title, objectives, hint)
-- with .entry.questId; zone headings and the like have none. The tracker's
-- other parts (header and filter band, the dark ground, the scroll arrows)
-- fade as the other quests do.
local parts, rows, bands = {}, {}, {}
local function Apply(othersAlpha, quests, timers)
	local tracker = _G.OneMoreQuestTracker
	if type(tracker) ~= "table" or not tracker.GetChildren then return false end
	local scroll
	for i = 1, ns.FillChildren(parts, tracker:GetChildren()) do
		local part = parts[i]
		if part.GetScrollChild then
			scroll = part
		else
			ns.FadeRelative(part, othersAlpha)
		end
	end
	for _, field in ipairs({ "background", "moreAbove", "moreBelow" }) do
		local region = rawget(tracker, field)
		if type(region) == "table" and region.SetAlpha then ns.FadeRelative(region, othersAlpha) end
	end
	local content = scroll and scroll:GetScrollChild()
	local found = false
	if content then
		for i = 1, ns.FillChildren(rows, content:GetChildren()) do
			local line = rows[i]
			if ns.Flag(line:IsShown()) then
				local entry = rawget(line, "entry")
				local quest = type(entry) == "table" and entry.questId
				local want = quest and (quests[quest] or (timers and timers[quest])) and true or false
				found = found or want
				ns.FadeRelative(line, want and 1 or othersAlpha)
			elseif line.cinematicOwnAlpha then
				-- (A row its pool hid while we had it faded (hideUnusedRows): back to
				-- full, or it shows dim when reused, as it never sets a row's
				-- alpha. The checkup 2026-12-09, fix card
				-- Tools/audits/2026-12-09-omq-hidden-rows.md. A field read a hidden row.)
				ns.FadeRelative(line, 1)
			end
		end
		-- Its soft bands behind the quests (three textures each, drawn on the
		-- scroll child itself, not on a row: Tracker/TrackerFrame.lua
		-- createBand) fade with the tracker's other parts, or they stay up as
		-- empty boxes (run q9b3b). It sets their look by color only, never
		-- SetAlpha, so theirs is plainly ours: set, not read back. (FadeRelative
		-- read them back and left 16 of 19 short of full after, run q865f.)
		for i = 1, ns.FillChildren(bands, content:GetRegions()) do
			local band = bands[i]
			if band.cinematicBandAlpha ~= othersAlpha then
				band.cinematicBandAlpha = othersAlpha
				band:SetAlpha(othersAlpha)
			end
		end
	end
	ns.questFocusOthersUp = othersAlpha < 1
	return found
end

ns.WhenAddonLoads(ADDON, function()
	AddPlateMarksRow()
	ns.FadeWithRow("quests", "quests", { "OneMoreQuestTracker" }, true, true)
	local buttons = {}
	for i = 1, 40 do buttons[i] = "OneMoreQuestItemButton" .. i end
	ns.FadeWithRow("quests", "quests", buttons, true, true)
	-- It hides the game's tracker (Hide, and again as it shows), but not in a
	-- fight while that's protected: the row fades it as usual meanwhile.
	-- Its windows, opened by the player: left alone.
	ns.LeaveAlone({ "OneMoreQuestLog", "OneMoreQuestSettings", "OneMoreQuestDiagram", "OneMoreQuestHintLadder",
		"OneMoreQuestDropWindow", "OneMoreQuestReport", "OneMoreQuestGamepadMenu" })
	ns.AddQuestFocusTracker(Apply, ADDON, function()
		local tracker = _G.OneMoreQuestTracker
		return tracker ~= nil and ns.Flag(tracker:IsShown())
	end)

	-- Its tracker is made at login, and its item buttons as a tracked quest
	-- first needs one: found at once (and hidden at once in CineMode) rather
	-- than showing till the next scan fades them.
	local seenButtons = 0
	local function NewButtons()
		local count = seenButtons
		while _G["OneMoreQuestItemButton" .. (count + 1)] do count = count + 1 end
		if count > seenButtons then
			seenButtons = count
			if ns.SnapLateFrames then ns.SnapLateFrames() end
		end
	end
	local login = CreateFrame("Frame")
	login:RegisterEvent("PLAYER_LOGIN")
	login:SetScript("OnEvent", function()
		login:UnregisterAllEvents()
		C_Timer.After(0, function()
			local tracker = _G.OneMoreQuestTracker
			if type(tracker) == "table" and tracker.HookScript then
				if ns.SnapLateFrames then ns.SnapLateFrames() end
				ns.TimedHookScript("Support/OneMoreQuest.lua", tracker, "OnShow", NewButtons)
			end
			local interface = Api()
			if interface then
				pcall(interface.On, "QUESTS_CHANGED", ForgetWants)
				pcall(interface.On, "TRACKED_CHANGED", NewButtons)
			end
		end)
	end)
end)

-- The addon kit (Tools/addon-kit): what's meant to differ with it loaded.
ns.AddonKitExpect("OneMoreQuest", "frame.quests", "ObjectiveTrackerFrame.*", "its quest tracker stands in: the game's hidden")
ns.AddonKitExpect("OneMoreQuest", "touch.ObjectiveTrackerFrame", "*", "its quest tracker stands in: the game's hidden")
-- Its post-hooks (hooksecurefunc: ours still run, before its own). Its
-- chronicle notes rewards taken and flights (GetQuestReward, TakeTaxiNode);
-- the quest log button closes the map on its window (ToggleQuestLog); and
-- as the game places windows it puts the map back where the player dragged
-- it by its own window's strip (UpdateUIPanelPositions: Map/MapDock.lua:267,
-- only with a spot it saved). Addon kit run q4ad9, 2026-12-07.
ns.AddonKitExpect("OneMoreQuest", "hook.GetQuestReward", "state", "its post-hook (its chronicle): ours still runs")
ns.AddonKitExpect("OneMoreQuest", "touch.GetQuestReward", "sameAsLogin", "its post-hook (its chronicle): ours still runs")
ns.AddonKitExpect("OneMoreQuest", "hook.TakeTaxiNode", "state", "its post-hook (its chronicle): ours still runs")
ns.AddonKitExpect("OneMoreQuest", "touch.TakeTaxiNode", "sameAsLogin", "its post-hook (its chronicle): ours still runs")
ns.AddonKitExpect("OneMoreQuest", "touch.ToggleQuestLog", "sameAsLogin", "its post-hook (its window beside the map): ours still runs")
ns.AddonKitExpect("OneMoreQuest", "hook.UpdateUIPanelPositions", "state", "its post-hook placing the map: ours still runs")
ns.AddonKitExpect("OneMoreQuest", "touch.UpdateUIPanelPositions", "sameAsLogin", "its post-hook placing the map: ours still runs")
