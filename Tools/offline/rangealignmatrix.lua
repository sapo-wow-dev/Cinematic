-- Range Vision's distance lined up by an end (a place's rangeYards<Place>Align; Position > Align text): what the words hang by on the
-- nameplate and the target frame, on every side, alone and with an icon; the other place's stay as they were:
--   python -I Tools/offline/run.py Tools/offline/rangealignmatrix.lua [forever|retail]
-- luacheck: ignore 111 112 113 121 122
RANGE_ENV_RECORD = true
local client = arg and arg[1] or "forever"
local env = dofile("Tools/offline/rangevisionenv.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local ns, Run, db = env.ns, env.Run, env.ns.db
env.EventMode()
ns.IsCineModeOn = function() return false end
db.handleRangeHint = true
local frame = CreateFrame("Frame", "TargetFrame", UIParent)
_G.TargetFrame = frame
frame.TargetFrameContainer = CreateFrame("Frame", nil, frame)
frame.TargetFrameContainer.Portrait = frame.TargetFrameContainer:CreateTexture()
frame:Show()
ns.RangeYards.Bracket = function() return 10, 15, true end
local function Words(place)
	local box = ns.rangeMarkBoxes[place]
	local line = box and box.words[1]
	local points = line and rawget(line.text, "_points")
	if not (points and line:IsShown()) then return "none" end
	local point, to, x, y = points[#points]:match("^(%u+)>.-:(%u+) (%S+),(%S+)$")
	return ("%s to %s %g,%g"):format(point, to, tonumber(x), tonumber(y))
end
Matrix.Run({
	name = "range-align", fixed = { client = client },
	dims = { { "place", { "Plate", "Frame" } }, { "side", { "above", "below", "left", "right", "on", "free" } }, { "marks", { "distance", "icon" } },
		{ "align", { "default", "left", "center", "right" } }, { "size", { "1", "2" } } },
	cell = function(c)
		env.Target(false)
		Run(0.5)
		env.Only()
		local other = c.place == "Plate" and "Frame" or "Plate"
		for _, place in ipairs({ c.place, other }) do
			local icon = place == c.place and c.marks == "icon"
			db["rangeLook" .. place], db["rangePlaceWhen" .. place] = icon and "spell" or "yards", "always"
			db["rangeCopy" .. place .. "2"], db["rangeLook" .. place .. "2"], db["rangePlaceWhen" .. place .. "2"] = icon or nil, icon and "yards" or nil, "always"
			db["rangeSpot" .. place], db["rangeYards" .. place .. "Align"], db["rangeYards" .. place .. "Size"] = "above", nil, nil
		end
		db["rangeSpot" .. c.place], db["rangeYards" .. c.place .. "Size"] = c.side, tonumber(c.size)
		if c.align ~= "default" then db["rangeYards" .. c.place .. "Align"] = c.align end
		ns.RangeHintRefresh()
		ns.RangeLooksRefresh()
		env.Answer(116, false)
		env.Target(true)
		Run(0.5)
		return Words(c.place) .. " | " .. Words(other)
	end,
	expect = function(c)
		local icon, tall = c.marks == "icon", c.place == "Plate" and 26 or 22
		local px = math.floor(12 * 1.1 * tonumber(c.size) + 0.5)
		local text
		if c.side == "right" then text = ("LEFT to LEFT %d,0"):format(icon and tall + 3 or 0)
		elseif c.side == "left" then text = ("RIGHT to RIGHT %d,0"):format(icon and -tall - 3 or 0)
		else
			local at = c.align == "left" and "LEFT" or c.align == "right" and "RIGHT" or ""
			local x = at == "LEFT" and -2 * px or at == "RIGHT" and 2 * px or 0
			local up = c.side == "above" and "BOTTOM" or (c.side == "below" or icon) and "TOP" or ""
			local point = up .. at
			if point == "" then point = "CENTER" end
			local y = not icon and 0 or c.side == "above" and tall + 5 or c.side == "below" and -tall - 5 or -tall / 2 - 4
			text = ("%s to %s %d,%d"):format(point, (c.side == "on" or c.side == "free") and "CENTER" or point, x, y)
		end
		return text .. " | BOTTOM to BOTTOM 0,0"
	end,
})
