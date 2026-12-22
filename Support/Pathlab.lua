-- Cinematic: PathLab, a route finder for WoW Forever (folder Pathlab). It draws
-- the fastest route to a goal on the world map and the minimap, with a
-- direction arrow, a bar of services and a small status box. (Notes on how it
-- works: Tools/addon-kit/addons/Pathlab.md.)
--
-- None of its frames is named but its copy window, and it keeps them in a
-- private table, so each row finds its frame among UIParent's unnamed children
-- by what's on it (the first match is kept, as Frames.lua walks them):
--  - Services bar (repair, inn, trainer... and its handle, which also holds the
--    arrow when its arrow is set to "PathLab icon"): the frame with one
--    texture, no mouse, and a bar inside that takes the mouse.
--  - Status box ("PathLab status": the text and time to goal): the draggable
--    frame of three textures and a 12 point text.
--  - Free arrow (its arrow set to "Free"): the draggable 48 x 48 frame of one
--    texture and a text.
-- Its route lines sit on the world map's canvas and on the Minimap, so they
-- follow those frames and have no row. It never sets its frames' alpha and
-- hooks no SetAlpha, so nothing is hooked here.
-- (For its test, Dev/PathlabSupportTest.lua.)
local _, ns = ...
local L = ns.L

-- What the frames read as (q0de8, Forever 2.17.0): a color texture's
-- GetVertexColor reads 1 1 1 1 and a file texture's GetTexture a number, so
-- neither tells them apart. Each is told by its shape instead: the kinds of
-- its parts, its mouse, its size.
local function Kinds(frame)
	local a, b, c, d = frame:GetRegions()
	return a and a:GetObjectType(), b and b:GetObjectType(), c and c:GetObjectType(), d and d:GetObjectType(), d
end

local function Number(value)
	return type(value) == "number" and not (issecretvalue and issecretvalue(value)) and value or nil
end

-- Its free arrow: no children, its arrow art and the distance text under it,
-- 48 x 48, draggable and clamped (PathLab/Arrow.lua:264-275).
local function IsArrow(frame)
	if frame:GetNumChildren() ~= 0 or frame:GetNumRegions() ~= 2 or not frame:IsMouseEnabled() then return false end
	local first, second = Kinds(frame)
	local width, height = Number(frame:GetWidth()), Number(frame:GetHeight())
	return first == "Texture" and second == "FontString" and width ~= nil and height ~= nil
		and math.abs(width - 48) < 1 and math.abs(height - 48) < 1 and frame:IsMovable()
end

-- Its status box: no children, a rim, a fill, a mark for Edit Mode and the
-- text, 12 point (PathLab/Status.lua:135-160).
local function IsStatus(frame)
	if frame:GetNumChildren() ~= 0 or frame:GetNumRegions() ~= 4 or not frame:IsMouseEnabled() or not frame:IsMovable() then
		return false
	end
	local one, two, three, four, label = Kinds(frame)
	if not (one == "Texture" and two == "Texture" and three == "Texture" and four == "FontString") then return false end
	local _, size = label:GetFont()
	return Number(size) == 12
end

-- Its services bar: one region (the blue highlight that shows while its
-- frames are moved) and its bar inside, which takes the mouse and holds the
-- handle, the icons and the badge, the frame itself taking none
-- (PathLab/Services.lua:609-640).
local function IsPanel(frame)
	if frame:GetNumChildren() < 1 or frame:GetNumRegions() ~= 1 or frame:IsMouseEnabled() or not frame:IsMovable() then
		return false
	end
	if (Kinds(frame)) ~= "Texture" then return false end
	local bar = frame:GetChildren()
	return bar ~= nil and bar:IsMouseEnabled() and bar:GetNumChildren() >= 3
end

-- A frame's answer is kept: its parts are all made when it is (so a no is a
-- no for good), and the scan asks about every unnamed frame on UIParent.
local function Memo(test)
	local kept = setmetatable({}, { __mode = "k" })
	return function(frame)
		if not ns.Reachable(frame) then return false end
		local known = kept[frame]
		if known == nil then
			local ok, yes = pcall(test, frame)
			known = ok and yes and true or false
			kept[frame] = known
		end
		return known
	end
end

local matchArrow, matchStatus, matchPanel = Memo(IsArrow), Memo(IsStatus), Memo(IsPanel)

for _, known in ipairs({
	{
		key = "pathlabPanel", label = "PathLab services bar", short = "PathLab services",
		about = L["its bar of services (repair, inn, trainer...) and its icon"],
		match = matchPanel,
	},
	{
		key = "pathlabStatus", label = "PathLab status box", short = "PathLab status",
		about = L["its box with the route text and time to goal"],
		match = matchStatus,
	},
	{
		key = "pathlabArrow", label = "PathLab arrow", short = "PathLab arrow",
		about = L["its free direction arrow"],
		note = L["Only there when its arrow is set to Free. On the PathLab icon, the arrow is part of the services bar."],
		match = matchArrow,
	},
}) do
	known.addon = "Pathlab"
	table.insert(ns.ADDON_FRAMES, known)
end

-- For its test (Dev/PathlabSupportTest.lua): its frames as found now.
function ns.PathlabFind()
	local found = {}
	for _, frame in ipairs({ UIParent:GetChildren() }) do
		-- (Reachable first: a forbidden frame errors on GetName, q6b52.)
		if ns.Reachable(frame) and not frame:GetName() then
			if not found.status and matchStatus(frame) then found.status = frame
			elseif not found.arrow and matchArrow(frame) then found.arrow = frame
			elseif not found.panel and matchPanel(frame) then found.panel = frame end
		end
	end
	return found
end

ns.WhenAddonLoads("Pathlab", function()
	-- Its copy window (the route as text to copy): opened on purpose.
	ns.LeaveAlone({ "PathlabCopySheet" })
end)

-- The addon kit's expectations (Tools/addon-kit/diff.py). The game's waypoint
-- frame shows (and is faded by us) because the kit's recipe sets a map pin as
-- PathLab's goal (Dev/PathlabSupportTest.lua), not because PathLab draws it.
-- Checked against v2.17.0 on Forever, run qfc11. (Literal strings: diff.py
-- reads these from this file's text.)
ns.AddonKitExpect("Pathlab", "touch.SuperTrackedFrame", "alpha", "the recipe's map pin shows the waypoint")
ns.AddonKitExpect("Pathlab", "touch.SuperTrackedFrame", "shown", "the recipe's map pin shows the waypoint")
ns.AddonKitExpect("Pathlab", "touch.SuperTrackedFrame", "visible", "the recipe's map pin shows the waypoint")
