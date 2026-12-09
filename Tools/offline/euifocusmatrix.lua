-- EllesmereUI's custom quest tracker rows under "Show just that quest"
-- (Support/EllesmereUI.lua's Apply, through ns.AddQuestFocusTracker), every
-- state (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-09-eui-hidden-rows.md):
--   python -I Tools/offline/run.py Tools/offline/euifocusmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/euifocusmatrix.lua forever --base <ref>
-- A row of its tracker holds the quest shown alone or another; while the
-- focus fades the others it is hidden (it hides the lines past those it uses,
-- EllesmereUIQuestTracker_Custom.lua) or stays up; the focus then ends or
-- goes on; the row shows again (reused). Each cell: the row's alpha then.
-- The rule (the checkup 2026-12-09, as OneMoreQuest's ee30725e): with the
-- focus over every row is back to full, hidden on the way or not; with it
-- on, the quest shown alone full and the others faded.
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
	if name == "EllesmereUI" then apply = fn end
	return real(fn, name, ...)
end
loaded.EllesmereUI, loaded.EllesmereUIQuestTracker = true, true
wow.Fire("ADDON_LOADED", "EllesmereUIQuestTracker")
assert(apply, "EllesmereUI's Apply not found")
ns.db.questRevealCollapse = false -- (Close the gaps off: the rows stay at their spots)

-- A stand-in for its tracker: a scroll frame whose scroll child holds the rows.
local function Part(kind)
	local p = { alpha = 1, shown = true }
	function p:GetAlpha() return self.alpha end
	function p:SetAlpha(a) self.alpha = a end
	function p:IsShown() return self.shown end
	function p:Show() self.shown = true end
	function p:Hide() self.shown = false end
	function p:GetObjectType() return kind or "Frame" end
	function p:GetHeight() return 14 end
	function p:ClearAllPoints() end
	function p:SetPoint() end
	return p
end
local FOCUSED, OTHER = 101, 202
local row
local function Fresh(quest)
	local child = Part()
	row = Part("Button")
	row.kind, row.id, row.lastX, row.lastY = "quest", quest, 0, 20
	local keep = Part("Button")
	keep.kind, keep.id, keep.lastX, keep.lastY = "quest", FOCUSED, 0, 0
	function row:GetParent() return child end
	function keep:GetParent() return child end
	function child:GetChildren() return keep, row end
	local scroll = Part("ScrollFrame")
	function scroll:GetScrollChild() return child end
	local tracker = Part()
	function tracker:GetChildren() return scroll end
	_G.EUI_CustomQuestTracker = tracker
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "eui-focus",
	fixed = { client = client },
	dims = {
		{ "quest", { "focused", "other" } },
		{ "hidden", { "yes", "no" } },
		{ "ended", { "yes", "no" } },
	},
	cell = function(c)
		Fresh(c.quest == "focused" and FOCUSED or OTHER)
		local alone = { [FOCUSED] = true }
		local ok, err = pcall(apply, 0.3, alone, nil, true)
		if not ok then return "error " .. tostring(err) end
		if c.hidden == "yes" then row:Hide() end
		if c.ended == "yes" then
			ok, err = pcall(apply, 1, {}, nil, false) -- (the last pass: the others back to full)
		else
			ok, err = pcall(apply, 0.3, alone, nil, true)
		end
		if not ok then return "error " .. tostring(err) end
		row:Show() -- (reused for a quest)
		if c.ended == "no" then
			ok, err = pcall(apply, 0.3, alone, nil, true) -- (the focus' walks go on)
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
