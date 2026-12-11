-- The Style tab over a row of looks (Unit Frames: Unit Style, Unit Cast
-- Style, Player Cast Style; Quest Vision: Quest Talk Style, Quest Item
-- Style), greyed and right-clicked twice, every mix of the looks' switches (the audit kit's matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-11-style-tab-group.md):
--   python -I Tools/offline/run.py Tools/offline/styletabgroupmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/styletabgroupmatrix.lua --base <ref>
-- Each cell: the tab greyed or lit, then which looks are on (as the page
-- reads them, held by the one over them too) after one right-click and after
-- a second (u: Unit Style, c: Unit Cast Style, p: Player Cast Style; t: Quest
-- Talk Style, i: Quest Item Style; - none).
-- The rule: the tab stands for all its looks, as an icon over tabs with
-- switches of their own: greyed only with every look off; a right-click
-- turns those on off, and the next brings just those back; with none kept,
-- the first look on, the ones under it as their own switches say.
-- (5a57ca8b: the tab followed the first look alone: Quest Vision's greyed
-- with Quest Item Style on, its right-click flipping Quest Talk Style only.
-- Unit Frames' cast looks sit under Unit Style, so there the first look
-- already stood for all: unchanged.)

local client = arg and arg[1] or "forever"
local timers = {}
local function RunTimers()
	local now = timers
	timers = {}
	for _, fn in ipairs(now) do pcall(fn) end
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	C_Timer.After = function(_, fn) timers[#timers + 1] = fn end -- luacheck: ignore 122
end)
RunTimers()
if ns.MakeLazyPages then ns.MakeLazyPages("styletabgroup test") end
RunTimers()

local db = ns.db
-- (Over the looks: Enable Style, the unit frames' feature (Interface's frames
-- switch over Unit Frames' Show) and Quest Vision: all on, so only the looks'
-- own switches decide.)
db.styleGeneral, db.handleFrames, db.showInUnits, db.questVision = true, true, true, true
local function Set(page, on)
	local key = ns.PageSwitchKey(page)
	assert(key, page .. ": no switch key")
	db[key] = on
end
local function OnList(looks)
	local out = ""
	for _, look in ipairs(looks) do
		if not ns.PageSwitchOff(look[2]) then out = out .. look[1] end
	end
	return out == "" and "-" or out
end
local function StyleTab(page)
	ns.OpenOptions(page)
	RunTimers()
	local canvas = ns.PageCanvas(page)
	local content = canvas and canvas.content
	for _, tab in ipairs(content and content.pageTabs and content.pageTabs.frames or {}) do
		if tab.label and tab.label:GetText() == ns.L["Style"] then return tab end
	end
end
local function Cell(looks, c)
	for _, look in ipairs(looks) do Set(look[2], c[look[1]] == "on") end
	db.groupKept = nil
	local tab = StyleTab(looks[1][2])
	if not tab then return "no Style tab" end
	local grey = tab.IsOff and tab.IsOff() and "greyed" or "lit"
	tab:GetScript("OnClick")(tab, "RightButton")
	local one = OnList(looks)
	tab:GetScript("OnClick")(tab, "RightButton")
	return grey .. ", 1: " .. one .. ", 2: " .. OnList(looks)
end

local Matrix = dofile("Tools/offline/matrix.lua")
local UNITS = { { "u", "Unit Style" }, { "c", "Unit Cast Style" }, { "p", "Player Cast Style" } }
Matrix.Run({
	name = "style-tab-group-units",
	fixed = { client = client },
	dims = { { "u", { "on", "off" } }, { "c", { "on", "off" } }, { "p", { "on", "off" } } },
	cell = function(c) return Cell(UNITS, c) end,
	pins = {
		-- (Unit Style off holds the cast looks off: off is right; on, they come back as they were.)
		{ "u=on c=on p=on", "lit, 1: -, 2: ucp" },
		{ "u=on c=on p=off", "lit, 1: -, 2: uc" },
		{ "u=on c=off p=on", "lit, 1: -, 2: up" },
		{ "u=on c=off p=off", "lit, 1: -, 2: u" },
		{ "u=off c=on p=on", "greyed, 1: ucp, 2: -" },
		{ "u=off c=on p=off", "greyed, 1: uc, 2: -" },
		{ "u=off c=off p=on", "greyed, 1: up, 2: -" },
		{ "u=off c=off p=off", "greyed, 1: u, 2: -" },
	},
})
local QUEST = { { "t", "Quest Talk Style" }, { "i", "Quest Item Style" } }
Matrix.Run({
	name = "style-tab-group-quest",
	fixed = { client = client },
	dims = { { "t", { "on", "off" } }, { "i", { "on", "off" } } },
	cell = function(c) return Cell(QUEST, c) end,
	pins = {
		{ "t=on i=on", "lit, 1: -, 2: ti" },
		{ "t=on i=off", "lit, 1: -, 2: t" },
		{ "t=off i=on", "lit, 1: -, 2: i" },
		{ "t=off i=off", "greyed, 1: t, 2: -" },
	},
})
