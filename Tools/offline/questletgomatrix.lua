-- The quest tracker let go while Just that quest has the rest of it faded (the
-- audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-26-quest-tracker-letgo.md, B190):
--   python -I Tools/offline/run.py Tools/offline/questletgomatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/questletgomatrix.lua retail --base <ref>
-- fade: what has the parts faded as it's let go: nothing (none), a quest's
-- reveal (quest), that reveal ending, the rest part way back (leaving), the
-- scenario's reveal (scenario), a running timer alone (timer: retail only), or
-- the Quest Log search's own list drawn over the tracker (list).
-- gaps: Close the gaps, the shown quest drawn as a copy up top, its own block
-- at 0. letgo: the group (the page's Show in off), the one frame (its fading
-- stopped), or another frame let go (other). after: nothing, or the tracker
-- managed again with the reveal still on (back); for the list, the search over.
-- Each cell: the boss list's alpha, the revealed quest's, another quest's, what
-- another addon's tracker was last told to fade its others to, and the copies.
-- The rule: a tracker let go has every part back, but the search's list keeps
-- the game's quests faded under it till the search is over.
local client = arg and arg[1] or "forever"
local now = 1000
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
-- luacheck: push ignore 111 112 113 121 122
GetTime = function() return now end
-- luacheck: pop
ns.Reachable = function(frame) return type(frame) == "table" end

-- A stand-in tracker: the scenario's section over one with two quests.
local function Part(top, regions)
	local p = { alpha = 1 }
	function p:GetAlpha() return self.alpha end
	function p:SetAlpha(a) self.alpha = a end
	function p:GetEffectiveAlpha() return self.alpha end
	function p.GetChildren() end
	function p.GetParent() return UIParent end
	function p.GetRegions() if regions then return regions end end
	function p.GetTop() return top end
	function p.GetBottom() return top - 40 end
	function p.GetHeight() return 40 end
	function p.GetEffectiveScale() return 1 end
	function p.IsVisible() return true end
	function p.IsShown() return true end
	function p.GetFrameStrata() return "LOW" end
	function p.GetFrameLevel() return 1 end
	function p.IsProtected() return false end
	return p
end
local SHOWN, OTHER = 4343, 4242
local tracker, quests, scenario = Part(900), Part(700), Part(880)
local text = CreateFrame("Frame"):CreateFontString()
rawset(text, "IsVisible", function() return true end)
rawset(text, "GetObjectType", function() return "FontString" end)
local blocks = { [OTHER] = Part(700), [SHOWN] = Part(600, text) }
quests.usedBlocks = { quests = blocks }
quests.Header = Part(740)
scenario.usedBlocks, scenario.StageBlock = {}, Part(860)
scenario.Header, scenario.ContentsFrame = Part(880), Part(860)
function scenario.GetChildren() return scenario.Header, scenario.ContentsFrame end
tracker.Header = Part(900)
tracker.modules = { scenario, quests }
_G.ObjectiveTrackerFrame = tracker
local another = Part(100)
_G.CineLetGoTestFrame = another
local line = Part(860)
line.GetParent = function() return scenario.StageBlock end

-- Another addon's tracker, faded with it.
local addonOthers = 1
ns.AddQuestFocusTracker(function(others)
	addonOthers = others
	ns.questFocusOthersUp = others < 1
	return false
end, "a test addon")

for _, key in ipairs({ "handleFrames", "handleQuests", "questRevealOnProgress", "questRevealOnlyThat" }) do
	ns.db[key] = true
end
ns.db.questRevealTime = 600

local entry
local function Manage()
	entry = { frame = tracker, alpha = 1, baseAlpha = 1, group = "quests", name = "ObjectiveTrackerFrame" }
	table.insert(ns.managed, entry)
end
local function Tick(showAll, seconds, timerOnly)
	local stop = now + seconds
	while now < stop - 1e-6 do
		now = now + 0.1
		ns.questFocusFading = nil
		ns.QuestFocusTick(entry, showAll, 0.1, timerOnly or false)
	end
end
local function Clean()
	for i = #ns.managed, 1, -1 do
		local e = ns.managed[i]
		if e.frame == tracker or e.frame == another then table.remove(ns.managed, i) end
	end
	ns.db.ignoredFrames.ObjectiveTrackerFrame, ns.db.ignoredFrames.CineLetGoTestFrame = nil, nil
end
local function Say(alpha) return alpha > 0.99 and "up" or alpha < 0.01 and "gone" or "part" end

local pins = {
	-- (Let go: every part back, no copies.)
	{ "", "boss=up quest=up other=up addon=up copies=no" },
	-- (Another frame let go: the reveal goes on.)
	{ "fade=quest letgo=other gaps=off", "boss=gone quest=up other=gone addon=gone copies=no" },
	{ "fade=quest letgo=other gaps=on", "boss=gone quest=gone other=gone addon=gone copies=yes" },
	{ "fade=leaving letgo=other after=nothing", "boss=part quest=up other=part addon=part copies=no" },
	{ "fade=scenario letgo=other", "boss=up quest=gone other=gone addon=gone copies=no" },
	-- (Managed again with the reveal still on: just that quest again.)
	{ "fade=quest after=back gaps=off", "boss=gone quest=up other=gone addon=gone copies=no" },
	{ "fade=quest after=back gaps=on", "boss=gone quest=gone other=gone addon=gone copies=yes" },
	{ "fade=scenario after=back", "boss=up quest=gone other=gone addon=gone copies=no" },
	-- (The search's own list: the game's quests stay faded under it till it's over.)
	{ "fade=list after=nothing", "boss=gone quest=gone other=gone addon=up copies=no" },
}
if client == "retail" then
	-- (Classic's trackers have no timers of their own: nothing faded there.)
	pins[#pins + 1] = { "fade=timer letgo=other", "boss=up quest=gone other=gone addon=gone copies=no" }
	pins[#pins + 1] = { "fade=timer after=back", "boss=up quest=gone other=gone addon=gone copies=no" }
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "quest-letgo",
	fixed = { client = client },
	dims = {
		{ "fade", { "none", "quest", "leaving", "scenario", "timer", "list" } },
		{ "gaps", { "on", "off" } },
		{ "letgo", { "group", "one", "other" } },
		{ "after", { "nothing", "back" } },
	},
	cell = function(c)
		ns.db.questRevealCollapse = c.gaps == "on"
		scenario.usedTimerBars = nil
		Clean()
		Manage()
		Tick(true, 4) -- (a clean start: everything up)
		entry.alpha = 0
		Tick(true, 1)
		if c.fade == "quest" or c.fade == "leaving" then
			ns.TestQuestReveal(SHOWN)
		elseif c.fade == "scenario" then
			ns.TestQuestReveal("scenario")
		elseif c.fade == "timer" then
			scenario.usedTimerBars = { [line] = Part(860) }
		end
		entry.alpha = 1
		Tick(c.fade == "none", 4, c.fade == "timer")
		if c.fade == "leaving" then Tick(true, 0.1) end
		if c.fade == "list" then ns.QuestSearchSet({ [SHOWN] = true }, true) end
		-- Let go.
		if c.letgo == "group" then
			ns.RemoveGroupFrames("quests")
		elseif c.letgo == "one" then
			ns.StopFading("ObjectiveTrackerFrame")
		else
			table.insert(ns.managed, { frame = another, alpha = 1, baseAlpha = 1, group = "extra:x", name = "CineLetGoTestFrame" })
			ns.StopFading("CineLetGoTestFrame")
		end
		if c.after == "back" then
			if c.fade == "list" then
				ns.QuestSearchSet(nil)
			else
				Clean()
				Manage()
				Tick(c.fade == "none" or c.fade == "leaving", 4, c.fade == "timer")
			end
		end
		local out = ("boss=%s quest=%s other=%s addon=%s copies=%s"):format(Say(scenario.Header.alpha),
			Say(blocks[SHOWN].alpha), Say(blocks[OTHER].alpha), Say(addonOthers), ns.QuestGapsUp() and "yes" or "no")
		if scenario.ContentsFrame.alpha ~= scenario.Header.alpha then out = out .. " contents differ" end
		-- (Everything back for the next cell.)
		ns.QuestSearchSet(nil)
		scenario.usedTimerBars = nil
		Clean()
		Manage()
		Tick(true, 4)
		return out
	end,
	pins = pins,
})
