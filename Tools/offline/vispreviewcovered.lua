-- A Vision page preview's pointed-at row when a popup is drawn over it (the
-- player's report, 2026-12-18: Range Vision's look list open over the rows, the
-- preview followed the row hidden underneath the mouse):
--   python -I Tools/offline/run.py Tools/offline/vispreviewcovered.lua [forever|retail] < /dev/null
-- The mouse is inside a watched row's box. Cells: what is under the mouse (the
-- row's own button, nothing, a popup above it by strata, a popup above it by
-- level, a frame below it) and the preview's pointed id. Rule: pointed only when
-- nothing sits on top of the row.
local client = arg and arg[1] or "forever"
local now = 100
local focus
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	GetTime = function() return now end
	-- luacheck: pop
end
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)
ns.ReportError = function() end
ns.MouseFocus = function() return focus end

-- (The stand-in frames keep no strata or level: each gets its own.)
local function Draw(frame, strata, level)
	rawset(frame, "GetFrameStrata", function() return strata end)
	rawset(frame, "GetFrameLevel", function() return level end)
	return frame
end
local page = CreateFrame("Frame", nil, UIParent)
local row = CreateFrame("Frame", nil, page)
Draw(row, "MEDIUM", 10)
rawset(row, "IsMouseOver", function() return true end)
local button = Draw(CreateFrame("Button", nil, row), "MEDIUM", 11)
local popupStrata = CreateFrame("Frame", nil, UIParent)
Draw(popupStrata, "DIALOG", 1)
local popupLevel = CreateFrame("Frame", nil, page)
Draw(popupLevel, "MEDIUM", 30)
local below = CreateFrame("Frame", nil, page)
Draw(below, "MEDIUM", 2)

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "vispreview-covered",
	fixed = { client = client },
	dims = { { "preview", { "generic", "heal plates" } }, { "under", { "row button", "nothing", "popup strata", "popup level", "frame below" } } },
	cell = function(c)
		focus = ({ ["row button"] = button, nothing = nil, ["popup strata"] = popupStrata,
			["popup level"] = popupLevel, ["frame below"] = below })[c.under]
		local preview
		if c.preview == "generic" then
			preview = ns.MakeVisionPreview(page, function(key) return ns.DEFAULTS[key] end, {
				keys = {}, Explain = function() return "" end, Paint = function() end })
		else
			preview = ns.MakeHealVisionPreview(page, 600, function(key) return ns.DEFAULTS[key] end)
		end
		preview:Watch(row, "place")
		for _ = 1, 3 do
			now = now + 0.1
			preview:GetScript("OnUpdate")(preview, 0.1)
		end
		return preview:Pointed() or "none"
	end,
	pins = {
		{ "under=row button", "place" },
		{ "under=nothing", "place" },
		{ "under=popup strata", "none" },
		{ "under=popup level", "none" },
		{ "under=frame below", "place" },
	},
})
