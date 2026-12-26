-- The areas' lists (Atmosphere, Visions) and what a row shows for a page's outside-CineMode choice (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-17-overview-outside-cinemode.md, B86):
--   python -I Tools/offline/run.py Tools/offline/overviewoutsidematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/overviewoutsidematrix.lua --base <ref>
-- A row for each page, its page switch on or off, its Allow outside CineMode tick on or off.
-- Each cell: what the row's dropdown reads and what the saved settings say the page does (Off, CineMode, Always; On for
-- a page with no such choice). One and the same, always (2026-12-25: every row here has the dropdown).
-- luacheck: push ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local lines = {}
local ns = dofile("Tools/offline/load.lua")(client, nil, function()
	rawset(_G, "CinematicDB", { loadQoL = true, resetKept = true })
	local root = { name = "Cinematic" }
	rawset(_G, "Settings", {
		RegisterCanvasLayoutCategory = function(_, name) root.name = name return root end,
		RegisterCanvasLayoutSubcategory = function(parent, frame, name)
			local sub = { name = name, parent = parent, frame = frame, SetExpanded = function() end,
				IsExpanded = function() return false end }
			if parent == root then lines[#lines + 1] = name end
			return sub
		end,
		RegisterAddOnCategory = function() end,
		OpenToCategory = function() end,
	})
end)
local main = ns.settingsCanvases and ns.settingsCanvases.CineMode
if not main then print("FAIL the Cinematic page is not there") os.exit(1) end
if ns.MakeLazyPages then ns.MakeLazyPages("the overview outside check") end
for _, general in ipairs({ "Effects", "Visions General" }) do
	local page = ns.settingsCanvases[general]
	while page and page ~= UIParent do page:Show() page = page:GetParent() end -- (a list is painted while it shows)
end
local lists = { ns.hubCardsMade.Atmosphere, ns.hubCardsMade.Visions }
local db = ns.GetDB()

-- (The tick of each page, by name: what the saved settings hold, the same on old code and new.)
local TICK = { Tint = "outsideCineTint", ["Tint Zones"] = "outsideCineZones", ["Tint Style"] = "outsideCineTintColor",
	 Letterbox = "outsideCineLetterbox", ["Heal Vision"] = "outsideCineHeal",
	Audio = "outsideCineMusic", ["Quest Vision"] = "outsideCineQuest", ["Roll Vision"] = "outsideCineRoll",
	Weather = "outsideCineWeather", ["Screen Effects"] = "outsideCineVignette" }

local function RowOf(name)
	for _, list in ipairs(lists) do
		for _, card in ipairs(list.cards) do
			if card.entry.open == name then return card.control, list end
		end
	end
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "overview-outside-cinemode",
	fixed = { client = client },
	dims = {
		{ "page", { "Tint", "Tint Zones", "Tint Style", "Letterbox", "Heal Vision", "Audio", "Quest Vision", "Roll Vision", "Weather",
			"Screen Effects", "Graphics+" } },
		{ "switch", { "on", "off" } },
		{ "tick", { "on", "off" } },
	},
	cell = function(c)
		-- (The hubs' General switches on first: a page under one that is off is held off.)
		for _, general in ipairs({ "Effects", "Visions General" }) do
			if ns.PageSwitchOff(general) then ns.FlipPageSwitch(general) end
		end
		local tick = TICK[c.page]
		if tick then db[tick] = c.tick == "on" end
		local wantOff = c.switch == "off"
		if ns.PageSwitchOff(c.page) ~= wantOff then ns.FlipPageSwitch(c.page) end
		local drop, list = RowOf(c.page)
		if not drop then return "no row" end
		list.Refresh()
		local reads
		if ns.PageSwitchOff(c.page) then reads = "Off"
		elseif tick then reads = db[tick] == true and "Always" or "CineMode"
		else reads = "On" end
		return ("shows=%s does=%s"):format(drop.label:GetText(), reads)
	end,
	pins = {
		{ "", "shows=Always does=Always" },
		{ "tick=off", "shows=CineMode does=CineMode" },
		{ "page=Graphics+", "shows=On does=On" }, -- (no choice of its own)
		{ "switch=off", "shows=Off does=Off" },
	},
})
-- luacheck: pop
