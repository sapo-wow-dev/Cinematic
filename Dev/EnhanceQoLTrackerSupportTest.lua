-- Cinematic (dev): Enhance QoL's Objective Tracker with ours (Support/
-- EnhanceQoLTracker.lua). Its ready recipe sets every category to Enhance
-- QoL (sorted again in place) and tracks up to three quests; the test hides its panel
-- with the Quest tracker row, then shows just one quest on it (with Close the
-- gaps off, then on), and checks all is back with CineMode off.
local _, ns = ...

local ADDON = "EnhanceQoLObjectiveTracker"
local PANEL = "EQOLObjectiveTrackerPanel"
local GLOBAL = "objectiveTrackerGlobalMode"
local CATEGORIES = { "objectiveTrackerQuests", "objectiveTrackerCampaign" }

local function DB()
	local addon = _G.EnhanceQoL
	return type(addon) == "table" and type(addon.db) == "table" and addon.db or nil
end

local function Panel() return _G[PANEL] end

local function Container()
	local panel = Panel()
	return panel and panel.scroll and panel.scroll:GetScrollChild()
end

-- Its quest blocks on screen: { { id, block }, ... }.
local function Blocks()
	local out = {}
	local container = Container()
	for _, module in ipairs(container and container.modules or {}) do
		for _, blocks in pairs(module.usedBlocks or {}) do
			for id, block in pairs(blocks) do
				if module.isQuest and type(id) == "number" and ns.Flag(block:IsVisible()) then
					out[#out + 1] = { id = id, block = block }
				end
			end
		end
	end
	return out
end

local function Tracked()
	local out = {}
	for i = 1, C_QuestLog.GetNumQuestWatches() do
		out[#out + 1] = C_QuestLog.GetQuestIDForQuestWatchIndex(i)
	end
	return out
end

ns.TestKit.DefineAddonReady(ADDON, {
	about = "EnhanceQoL's own objective tracker on screen with tracked quests",
	ready = function()
		if not DB() then return false, "EnhanceQoL's settings aren't loaded" end
		if not (Panel() and ns.Flag(Panel():IsShown())) then return false, "its tracker panel isn't up" end
		if #Blocks() == 0 then return false, "no quest on its tracker (is your quest log empty?)" end
		return true
	end,
	make = function(r)
		local db = DB()
		if not db then return end
		local changed = false
		local function Put(key, value)
			if db[key] ~= value then
				r:Keep("eqolt:" .. key, db[key] == nil and "<nil>" or db[key])
				db[key] = value
				changed = true
				r:Log(("set its %s = %s"):format(key, value))
			end
		end
		Put(GLOBAL, "eqolOnly")
		for _, key in ipairs(CATEGORIES) do
			if db[key] and db[key] ~= "eqolOnly" then Put(key, "inherit") end
		end
		local added = {}
		for i = 1, C_QuestLog.GetNumQuestLogEntries() do
			if #Tracked() >= 3 then break end
			local info = C_QuestLog.GetInfo(i)
			if info and not info.isHeader and not info.isHidden and info.questID
				and C_QuestLog.GetQuestWatchType(info.questID) == nil then
				C_QuestLog.AddQuestWatch(info.questID)
				added[#added + 1] = info.questID
			end
		end
		if #added > 0 then r:Keep("eqolt:tracked", table.concat(added, ",")) end
		-- (It sorts its categories at load: sorted again here through its own
		-- tracker table, as its Settings.lua does. No Reload: a step doesn't
		-- resume after one, so the addon kit's probes would be left out.)
		local tracker = _G.EnhanceQoL.ObjectiveTracker
		if changed and tracker and tracker.Apply then
			for _, section in ipairs(tracker.sections) do
				local mode = db[section.key]
				section.mode = (mode == nil or mode == "inherit") and db[GLOBAL] or mode
			end
			tracker.Apply()
		end
		r:Sleep(2)
	end,
	putBack = function(extra)
		local db, said = DB(), {}
		for key, value in pairs(extra) do
			local name = type(key) == "string" and key:match("^eqolt:(.+)$")
			if name == "tracked" then
				for id in tostring(value):gmatch("%d+") do
					pcall(C_QuestLog.RemoveQuestWatch, tonumber(id))
				end
				said[#said + 1] = "quests untracked"
			elseif name and db then
				if value == "<nil>" then value = nil end
				db[name] = value
				said[#said + 1] = name
			end
		end
		return #said > 0 and ("EnhanceQoL put back (takes at your next reload): " .. table.concat(said, ", ")) or nil
	end,
	guide = {
		"Quest log empty? Accept two quests from NPCs with a yellow ! over their heads.",
	},
})

local function ForceRow(state)
	ns.db.frameForce.quests = state
	if ns.db.frameForceAt then ns.db.frameForceAt.quests = state and GetTime() or nil end
	ns.RefreshFrameForce()
end

local function CineMode(on)
	if ns.IsCineModeOn() ~= on and Cinematic_ToggleCineMode then Cinematic_ToggleCineMode() end
end

-- How many blocks are wrong for "just quest": it up (or, with the gaps closed,
-- faded in its place with its copy at the top), the others faded.
local function Wrong(r, quest, mine, label)
	local wrong = 0
	for _, each in ipairs(Blocks()) do
		local alpha = each.block:GetAlpha()
		local bad
		if each.id == quest then
			bad = mine and math.abs(alpha - mine) > 0.05
		else
			bad = alpha > 0.05
		end
		if bad then
			wrong = wrong + 1
			r:Log(("%s: quest %d's block at %.2f"):format(label, each.id, alpha))
		end
	end
	return wrong
end

local function Reveal(r, collapse)
	local label = collapse and "gaps closed" or "gaps open"
	CineMode(false)
	r:Set("questRevealOnProgress", true)
	r:Set("questRevealOnlyThat", true)
	r:Set("questRevealCollapse", collapse)
	r:Sleep(1)
	local blocks = Blocks()
	if #blocks < 2 then r:Skip("fewer than two quests on its tracker") return end
	local quest = blocks[#blocks].id -- (the lowest listed: a gap above it)
	CineMode(true)
	r:Sleep(4)
	local panel = Panel()
	r:Verdict(panel:GetEffectiveAlpha() < 0.05, label .. ": faded in CineMode before the reveal")
	ns.TestQuestReveal(quest)
	r:Sleep(2.5)
	r:Log(("%s: revealed quest %d of %d, panel %.2f, %s"):format(label, quest, #blocks,
		panel:GetEffectiveAlpha(), ns.QuestFocusDrawn()))
	r:Verdict(panel:GetEffectiveAlpha() > 0.5, label .. ": the reveal brought its tracker up")
	-- (With the gaps closed its block may move up: 0 in place, copied.)
	local mine
	if not collapse then mine = 1 end
	local wrong = Wrong(r, quest, mine, label)
	r:Verdict(wrong == 0, ("%s: only quest %d shows (%d blocks wrong)"):format(label, quest, wrong))
	r:Shot(label .. ": just one quest on EnhanceQoL's tracker")
	CineMode(false)
	r:Sleep(2)
	local short = 0
	for _, each in ipairs(Blocks()) do
		if each.block:GetAlpha() < 0.95 then short = short + 1 end
	end
	r:Verdict(short == 0, ("%s: CineMode off, every quest back at full (%d not)"):format(label, short))
	r:Shot(label .. ": back with CineMode off")
end

ns.TestKit.Define({
	name = "eqoltracker",
	key = "eqolTrackerSupportTest",
	title = "EnhanceQoL's objective tracker with ours",
	about = "Its tracker under the Quest tracker row, and Just that quest on it, gaps open and closed",
	needs = "EnhanceQoL on, two quests in your log, out of a fight",
	gamepad = false,
	addons = { "EnhanceQoL", "EnhanceQoLObjectiveTracker" },
	context = function()
		return ("panel: %s, shown: %s, blocks: %d, game tracker modules: %s"):format(tostring(Panel() ~= nil),
			tostring(Panel() ~= nil and Panel():IsShown()), #Blocks(),
			tostring(_G.ObjectiveTrackerFrame and _G.ObjectiveTrackerFrame:HasAnyModules()))
	end,
	putBack = function(extra)
		ForceRow(extra.questsForce ~= "<nil>" and extra.questsForce or nil)
		return "Quest tracker row as it was"
	end,
	steps = {
		{ key = "setup", title = "its tracker up (hands off)", run = function(r)
			r:AddonReady(ADDON)
			r:Verdict(Panel() ~= nil and #Blocks() > 0, ("its tracker shows %d quests"):format(#Blocks()))
		end },
		{ key = "row", title = "the Quest tracker row (hands off)", seconds = 8, run = function(r)
			r:Keep("questsForce", ns.db.frameForce.quests or "<nil>")
			local panel = Panel()
			if not panel then r:Skip("no panel") return end
			ForceRow("hide")
			r:Sleep(3)
			r:Verdict(panel:GetEffectiveAlpha() < 0.05,
				("hidden by the row (%.2f)"):format(panel:GetEffectiveAlpha()))
			r:Shot("its tracker hidden by the Quest tracker row", { behind = panel })
			ForceRow("show")
			r:Sleep(3)
			r:Verdict(panel:GetEffectiveAlpha() > 0.95,
				("back with the row (%.2f)"):format(panel:GetEffectiveAlpha()))
			ForceRow(nil)
		end },
		{ key = "focus", title = "Just that quest on it (hands off)", seconds = 30, run = function(r)
			r.cineAllowed = true
			Reveal(r, false)
			Reveal(r, true)
			-- (A search of the quest log with its list on the game's tracker:
			-- this one is left as it is, not emptied.)
			local blocks = Blocks()
			if #blocks >= 2 then
				CineMode(true)
				r:Sleep(3)
				local listed = ns.QuestSearchSet({ [blocks[1].id] = true }, true, true)
				r:Sleep(2)
				local faded = 0
				for _, each in ipairs(Blocks()) do
					if each.block:GetAlpha() < 0.95 then faded = faded + 1 end
				end
				r:Verdict(faded == 0, ("a search list up (%s): none of its quests faded (%d)"):format(tostring(listed), faded))
				ns.QuestSearchSet(nil)
				r:Sleep(1)
			end
			CineMode(false)
			r.cineAllowed = false
		end },
	},
})
