-- Cinematic: Questie, whose tracker stands in for the game's quest tracker.
-- Its tracker and its quest item buttons fade with the Quest tracker row on
-- the Standard Frames page, so they come up with it as you make progress.
--
-- The item buttons are top-level (on UIParent, beside the tracker or in it)
-- and set their own alpha (its fade-out option): they're its own frames, so
-- they're hooked. The tracker leaves its own alpha alone.
--
-- It draws objective icons of its own on nameplates and the target frame (on
-- to start with, each its own option). Quest Vision's Questie's icons
-- dropdown picks which shows where both would: ours (Questie's hidden there:
-- PlateParts' RefreshQuestIcon and ns.QuestieTargetIcon below), Questie's
-- (ours steps aside, unit by unit: ns.QuestieMarks) or both. Where ours is
-- off, Questie's nameplate icon still goes where ours would (PlateParts). Our
-- quest item button steps aside for an item it has a button for
-- (ns.QuestieItemButton).
--
-- Mobs the game and our learned drops say nothing about (Troll Necklace
-- Bounty's trolls): Quest Vision asks Questie last (ns.QuestieMobObjective),
-- so our mark and its progress show there too. Asked live, none of its data
-- kept or shipped. With only its database on (QuestieDB, an addon of its own),
-- that is asked instead, by the call it has for other addons
-- (ns.QuestieDBDrops).
local ADDON_NAME, ns = ...
local _, _, C_Timer = ns.TimedFile("Support/Questie.lua")
local L = ns.L

-- Advanced Frames page (no columns: it follows the Quest tracker row).
table.insert(ns.ADDON_NOTES, {
	addon = "Questie", label = "Questie",
	works = L["Follows the Objective tracker row"],
	about = L["Questie's tracker and quest item buttons fade with the Objective tracker row."],
})

-- Quest Vision's Questie's icons choice: "ours", "questie" or "both".
function ns.QuestieIconsMode()
	local mode = ns.Setting("questieIcons")
	return (mode == "questie" or mode == "both") and mode or "ours"
end

-- Whether our quest mark steps aside for Questie's objective icon on the
-- unit: on its nameplate, or with onTargetFrame on the target frame. Only
-- with Questie's icons winning. Its own checks, as it draws: its option, none
-- in instances on Forever, and an unfinished objective it knows for the NPC
-- (quests it doesn't know keep our mark). Unreadable counts as no.
function ns.QuestieMarks(unit, onTargetFrame)
	local questie, loader = _G.Questie, _G.QuestieLoader
	local profile = questie and questie.db and questie.db.profile
	if not (profile and loader and profile[onTargetFrame and "nameplateTargetFrameEnabled" or "nameplateEnabled"]) then
		return false
	end
	if not ns.Setting("questVision") or ns.QuestieIconsMode() ~= "questie" or (questie.IsForever and IsInInstance()) then
		return false
	end
	local okGuid, guid = pcall(UnitGUID, unit)
	if not okGuid or type(guid) ~= "string" or (issecretvalue and issecretvalue(guid)) then
		return false
	end
	local plates = loader:ImportModule("QuestieNameplate")
	if type(plates.GetIcon) ~= "function" then
		return false
	end
	local okIcon, icon = pcall(plates.GetIcon, guid)
	return okIcon and icon ~= nil
end

-- Questie's icon on the target frame: a plain unnamed frame with an .Icon it
-- puts on the target frame (a new one each time it draws one). With ours
-- showing there and ours winning (yield), it's made see-through; otherwise
-- what we made see-through is put back.
local hiddenTargetIcons = {}
function ns.QuestieTargetIcon(yield)
	if not yield then
		for frame in pairs(hiddenTargetIcons) do
			frame:SetAlpha(1)
			hiddenTargetIcons[frame] = nil
		end
		return
	end
	local parent = _G.TargetFrame
	if not (_G.QuestieLoader and parent and ns.QuestieIconsMode() == "ours") then
		return
	end
	for _, child in ipairs({ parent:GetChildren() }) do
		if ns.Reachable(child) and rawget(child, "Icon") and not child:GetName()
			and child:GetObjectType() == "Frame" then
			child:SetAlpha(0)
			hiddenTargetIcons[child] = true
		end
	end
end

-- Its item buttons, one per quest you can hold (made up front): as many as
-- the game says you can take (40 on Forever; 35 before, so 36-40 never faded).
local function ItemButtons()
	local max = C_QuestLog and C_QuestLog.GetMaxNumQuestsCanAccept
	local ok, count = pcall(max or error)
	return (ok and type(count) == "number" and count > 0) and count or 40
end

-- Whether Questie's tracker has a button up for the item. Read off its buttons,
-- so a quest it doesn't track, or has collapsed, keeps ours. Never with
-- questItemFade unticked.
function ns.QuestieItemButton(itemID)
	if not (_G.Questie and ns.QuestVisionSetting("questItemFade")) then
		return false
	end
	for i = 1, ItemButtons() do
		local button = _G["Questie_ItemButton" .. i]
		if button and button.itemId == itemID and ns.Flag(button:IsVisible()) then
			return true
		end
	end
	return false
end

-- Whether Questie knows the mob for an objective of yours not done yet, and
-- that objective's words in your quest log (then a second one's, if it has
-- two): true, words, words2, or false. By its list of objectives per mob, as
-- its own nameplate icon goes (lookupByKey: { questId, objective } each), not
-- its tooltip's lines: those have your party's objectives too. What's done is
-- the quest log's say; an objective of its own making (a source item: no
-- Update, or an Index past the log's) isn't one of the log's, so not counted.
function ns.QuestieMobObjective(npcID)
	local loader = _G.QuestieLoader
	local read = C_QuestLog and C_QuestLog.GetQuestObjectives
	if not (loader and npcID and read) then return false end
	local ok, found, words, words2 = pcall(function()
		local byKey = loader:ImportModule("QuestieTooltips").lookupByKey
		local any, first, second = false, nil, nil
		for _, entry in pairs(byKey and byKey["m_" .. npcID] or {}) do
			local theirs = entry.objective
			local index = theirs and theirs.Update and not theirs.IsSourceItem and not theirs.IsRequiredSourceItem and theirs.Index
			local objectives = index and not ns.QuestDone(entry.questId) and read(entry.questId)
			local mine = objectives and objectives[index]
			if mine and not mine.finished then
				local text = type(mine.text) == "string" and mine.text or nil
				any = true
				-- (In the words' order: pairs has none, and the ring's halves would swap.)
				if text and (not first or text < first) then
					first, second = text, first
				elseif text and text ~= first and (not second or text < second) then
					second = text
				end
			end
		end
		return any, first, second
	end)
	if not (ok and found) then return false end
	return true, words, words2
end

-- The items a quest asks for and the mobs that drop each, by QuestieDB alone:
-- { { id, name, mobs = { [npcID] = true } }, ... }, or nil. Only without
-- Questie itself (its own list knows more), and not with Questie's support box
-- off. An item over MOST_KINDS kinds of mob drop (Healing Potion: 644) is left
-- out: near every mob would be marked. Its answers don't change in a session,
-- so each quest's is asked once. (Contract 6: the first with GetLibQuestieDB.
-- One it no longer supports gives no library, and it tells the player itself.)
local MOST_KINDS = 100
local database -- (its library, false if it gave none, nil until asked)
local questDrops = {} -- [questID] = the list above, or false
function ns.QuestieDBDrops(questID)
	if not ns.AddonUp("QuestieDB") or ns.AddonUp("Questie") or ns.AddonSupportOffAtLoad("Questie") then return nil end
	if database == nil then
		local ok, lib = pcall(_G.GetLibQuestieDB or error, 6, ADDON_NAME)
		database = ok and type(lib) == "table" and lib or false
	end
	if not database then return nil end
	if questDrops[questID] ~= nil then return questDrops[questID] or nil end
	local list = {}
	pcall(function()
		-- (objectives[3]: the items, { itemID, ... } each.)
		local wanted = database.Quest.Get(questID, "objectives")
		for _, item in pairs(wanted and wanted[3] or {}) do
			local drops = database.Item.Get(item[1], "npcDrops")
			if type(drops) == "table" and #drops > 0 and #drops <= MOST_KINDS then
				local mobs = {}
				for _, npcID in pairs(drops) do mobs[npcID] = true end
				list[#list + 1] = { id = item[1], name = database.Item.Get(item[1], "name"), mobs = mobs }
			end
		end
	end)
	questDrops[questID] = #list > 0 and list or false
	return questDrops[questID] or nil
end

ns.WhenAddonLoads("Questie", function()
	-- (It learns a quest's mobs some seconds after login or taking the quest:
	-- Quest Vision's kept answers are read once more after. A field set a call.)
	local loader = _G.QuestieLoader
	local okTips, tips = pcall(function() return loader:ImportModule("QuestieTooltips") end)
	if okTips and type(tips) == "table" and type(tips.RegisterObjectiveTooltip) == "function" then
		hooksecurefunc(tips, "RegisterObjectiveTooltip", function()
			if ns.QuestMobsReadAgain then ns.QuestMobsReadAgain() end
		end)
	end
	ns.FadeWithRow("quests", "quests", { "Questie_BaseFrame" })
	-- With its tracker on, it hides the game's. In a fight the game can show
	-- its tracker again, and Questie can't hide it till the fight's over, so
	-- it holds it at alpha 0 meanwhile. We fade relative to that alpha
	-- rather than writing ours back over it, which brought the game's
	-- tracker up beside Questie's for the rest of the fight. With its
	-- tracker off, the alpha is the game's own 1 and the row fades it as
	-- usual.
	ns.FollowOwnAlpha({ "ObjectiveTrackerFrame" })
	local buttons = {}
	for i = 1, ItemButtons() do
		buttons[i] = "Questie_ItemButton" .. i
	end
	ns.FadeWithRow("quests", "quests", buttons, true, true)
	-- Its tracker is made seconds after the loading screen, past the login
	-- window, hidden, and shown about a second later: snapped to hidden as
	-- soon as it's made, while it's still hidden, so it never shows (waiting
	-- for it to show let it flash for a moment). Its first show snaps again,
	-- in case CineMode wasn't on yet as it was made.
	local checks = 0
	local watch
	watch = C_Timer.NewTicker(0.1, function()
		checks = checks + 1
		local base = _G.Questie_BaseFrame
		local made = type(base) == "table" and base.HookScript ~= nil
		if made or checks >= 600 then
			watch:Cancel()
			if made and ns.SnapLateFrames then
				ns.SnapLateFrames()
				local shown = false
				ns.TimedHookScript("Support/Questie.lua", base, "OnShow", function()
					if shown then return end
					shown = true
					ns.SnapLateFrames()
				end)
			end
		end
	end)
end)

-- The lines Questie adds to a mob's tooltip (quest titles, objectives, the
-- quests it starts or ends), as Questie itself gives them: text -> true. The
-- Tooltips page takes them out by its Quest lines row. Asked of Questie, not
-- guessed from how its lines look: its titles come with a level in front, an
-- icon, "(Complete)" behind and more, and each guess missed the next one.
-- Empty without Questie, or for a unit whose ID can't be read (in fights).
function ns.QuestieTooltipLines(unit)
	local lines = {}
	pcall(function()
		local loader = _G.QuestieLoader
		if not (loader and unit) then
			return
		end
		local guid = UnitGUID(unit)
		if type(guid) ~= "string" or (issecretvalue and issecretvalue(guid)) then
			return
		end
		local kind, _, _, _, _, id = strsplit("-", guid)
		if kind ~= "Creature" and kind ~= "Vehicle" then
			return
		end
		local tooltips = loader:ImportModule("QuestieTooltips")
		for _, text in pairs(tooltips.GetTooltip("m_" .. id) or {}) do
			lines[text] = true
		end
	end)
	return lines
end

-- Whether Questie has an unfinished objective for the mob ("4/8 Goretusk
-- Liver": a count short of its total among its tooltip lines). It knows the
-- mobs that drop a quest's items, which the game's own tooltip doesn't say.
-- (The Tooltips page's No wait for list.)
function ns.QuestieObjectiveMob(unit)
	for text in pairs(ns.QuestieTooltipLines(unit)) do
		if type(text) == "string" then
			local have, need = text:match("(%d+)%s*/%s*(%d+)")
			if have and tonumber(have) < tonumber(need) then
				return true
			end
		end
	end
	return false
end

-- The addon kit (Tools/addon-kit): what's meant to differ with Questie loaded.
ns.AddonKitExpect("Questie", "frame.quests", "ObjectiveTrackerFrame.*", "its quest tracker stands in: the game's hidden")
ns.AddonKitExpect("Questie", "touch.ObjectiveTrackerFrame", "*", "its quest tracker stands in: the game's hidden")
ns.AddonKitExpect("Questie", "hook.StaticPopup_Show", "state", "its hooksecurefunc: ours still runs, before its own")
ns.AddonKitExpect("Questie", "touch.StaticPopup_Show", "sameAsLogin", "its hooksecurefunc: ours still runs, before its own")
