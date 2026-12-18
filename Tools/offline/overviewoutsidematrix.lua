-- The Overview's rows and what they show for a page's outside-CineMode choice (the audit kit's matrix,
-- Tools/offline/matrix.lua; fix card Tools/audits/2026-12-17-overview-outside-cinemode.md, B86):
--   python -I Tools/offline/run.py Tools/offline/overviewoutsidematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/overviewoutsidematrix.lua --base <ref>
-- A row of the Overview for each page, its page switch on or off, its Allow outside CineMode tick on or off.
-- Each cell: the control the row shows (the pill, or the rounded dropdown) and what the saved settings say
-- the page does (Off, CineMode, Always; On for a page with no such choice).
-- The rule (the user, 2026-12-17, B86): a page that can work outside CineMode (Tint, Letterbox, Vision pages,
-- nameplates, audio, cameras...) shows the dropdown, the others keep the pill. Before it, the hub tabs' cards
-- were hidden and no control set the tick.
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
main:Show()
main.PickTab(1)
local canvas = main.hubLists[1]
local db = ns.GetDB()

-- (The tick of each page, by name: what the saved settings hold, the same on old code and new.)
local TICK = { Tint = "outsideCineTint", Letterbox = "outsideCineLetterbox", ["Heal Vision"] = "outsideCineHeal",
	Audio = "outsideCineMusic", ["Quest Vision"] = "outsideCineQuest" }

local function RowOf(name)
	for _, tile in ipairs(canvas.overviewTiles) do
		for _, row in ipairs(tile.rows) do
			if row.name == name then return row end
		end
	end
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "overview-outside-cinemode",
	fixed = { client = client },
	dims = {
		{ "page", { "Tint", "Letterbox", "Heal Vision", "Audio", "Quest Vision", "Weather", "Screen Effects" } },
		{ "switch", { "on", "off" } },
		{ "tick", { "on", "off" } },
	},
	cell = function(c)
		-- (The hubs' General switches on first: a page under one that is off is held off.)
		for _, tile in ipairs(canvas.overviewTiles) do
			if ns.PageSwitchOff(tile.def.general) then ns.FlipPageSwitch(tile.def.general) end
		end
		local tick = TICK[c.page]
		if tick then db[tick] = c.tick == "on" end
		local wantOff = c.switch == "off"
		if ns.PageSwitchOff(c.page) ~= wantOff then ns.FlipPageSwitch(c.page) end
		canvas.overviewPaint()
		local row = RowOf(c.page)
		if not row then return "no row" end
		local control = (row.drop and row.drop:IsShown()) and "dropdown" or "pill"
		local reads
		if ns.PageSwitchOff(c.page) then reads = "Off"
		elseif tick then reads = db[tick] == true and "Always" or "CineMode"
		else reads = "On" end
		return ("control=%s reads=%s"):format(control, reads)
	end,
	pins = {
		{ "", "control=pill reads=On" },
		{ "switch=off", "control=pill reads=Off" },
		-- (A page with the choice shows the dropdown; what it reads follows its switch and tick.)
		-- (Atmosphere's Tint, Letterbox and Audio, 2026-12-18, the user: plain pills here, the header's dropdown
		-- the one Always; what the page does (reads) is as before, and they keep Show in on their pages.)
		{ "page=Tint", "control=pill reads=Always" },
		{ "page=Letterbox", "control=pill reads=Always" },
		{ "page=Heal Vision", "control=dropdown reads=Always" },
		{ "page=Audio", "control=pill reads=Always" },
		{ "page=Quest Vision", "control=dropdown reads=Always" },
		{ "page=Tint tick=off", "control=pill reads=CineMode" },
		{ "page=Letterbox tick=off", "control=pill reads=CineMode" },
		{ "page=Heal Vision tick=off", "control=dropdown reads=CineMode" },
		{ "page=Audio tick=off", "control=pill reads=CineMode" },
		{ "page=Quest Vision tick=off", "control=dropdown reads=CineMode" },
		{ "page=Tint switch=off", "control=pill reads=Off" },
		{ "page=Letterbox switch=off", "control=pill reads=Off" },
		{ "page=Heal Vision switch=off", "control=dropdown reads=Off" },
		{ "page=Audio switch=off", "control=pill reads=Off" },
		{ "page=Quest Vision switch=off", "control=dropdown reads=Off" },
	},
})
-- luacheck: pop
