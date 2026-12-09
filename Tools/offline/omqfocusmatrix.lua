-- OneMoreQuest's tracker rows under "Show just that quest" (Support/OneMoreQuest.lua's
-- Apply, through ns.AddQuestFocusTracker), every state (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-09-omq-hidden-rows.md):
--   python -I Tools/offline/run.py Tools/offline/omqfocusmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/omqfocusmatrix.lua forever --base <ref>
-- A row of its tracker holds the quest shown alone or another; while the
-- focus fades the others it is hidden (its pool hides rows it doesn't use:
-- TrackerFrame.lua hideUnusedRows) or stays up; the focus then ends or goes
-- on; the row shows again (reused). Each cell: the row's alpha then.
-- The rule (the checkup 2026-12-09): with the focus over every row is back
-- to full, hidden on the way or not; with it on, the quest shown alone full
-- and the others faded.
local client = arg and arg[1] or "forever"
local loaded = {}
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	C_AddOns.IsAddOnLoaded = function(name) return loaded[name] == true end
	IsAddOnLoaded = C_AddOns.IsAddOnLoaded
	-- luacheck: pop
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
local apply
local real = ns.AddQuestFocusTracker
ns.AddQuestFocusTracker = function(fn, name, ...)
	if name == "OneMoreQuest" then apply = fn end
	return real(fn, name, ...)
end
loaded.OneMoreQuest = true
wow.Fire("ADDON_LOADED", "OneMoreQuest")
assert(apply, "OneMoreQuest's Apply not found")

-- A stand-in for its tracker: a scroll frame whose scroll child holds the rows.
local function Part()
	local p = { alpha = 1, shown = true }
	function p:GetAlpha() return self.alpha end
	function p:SetAlpha(a) self.alpha = a end
	function p:IsShown() return self.shown end
	function p:Show() self.shown = true end
	function p:Hide() self.shown = false end
	return p
end
local FOCUSED, OTHER = 101, 202
local row, content, scroll
local function Fresh(quest)
	row = Part()
	row.entry = { questId = quest }
	local keep = Part()
	keep.entry = { questId = FOCUSED }
	content = Part()
	function content:GetChildren() return row, keep end
	function content:GetRegions() end
	scroll = Part()
	function scroll:GetScrollChild() return content end
	local tracker = Part()
	function tracker:GetChildren() return scroll end
	_G.OneMoreQuestTracker = tracker
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "omq-focus",
	fixed = { client = client },
	dims = {
		{ "quest", { "focused", "other" } },
		{ "hidden", { "yes", "no" } },
		{ "ended", { "yes", "no" } },
	},
	cell = function(c)
		Fresh(c.quest == "focused" and FOCUSED or OTHER)
		local alone = { [FOCUSED] = true }
		local ok, err = pcall(apply, 0.3, alone)
		if not ok then return "error " .. tostring(err) end
		if c.hidden == "yes" then row:Hide() end
		if c.ended == "yes" then
			ok, err = pcall(apply, 1, {}) -- (the last pass: the others back to full)
		else
			ok, err = pcall(apply, 0.3, alone)
		end
		if not ok then return "error " .. tostring(err) end
		row:Show() -- (reused for a quest)
		if c.ended == "no" then
			ok, err = pcall(apply, 0.3, alone) -- (the focus' walks go on)
			if not ok then return "error " .. tostring(err) end
		end
		return ("alpha=%.1f"):format(row:GetAlpha())
	end,
	pins = {
		{ "ended=yes", "alpha=1.0" },
		{ "ended=no quest=focused", "alpha=1.0" },
		{ "ended=no quest=other", "alpha=0.3" },
	},
})
