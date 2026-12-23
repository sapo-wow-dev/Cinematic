-- The quest mark's spot beside a name shown alone, when the name is drawn at
-- another scale than the health bar (Fixed size, the name's scale counter;
-- the user, 2026-12-23: the mark sat far up-left of a big red name):
--   python -I Tools/offline/run.py Tools/offline/questiconscale.lua [forever|retail]
-- Each cell: the mark's spot (x, y from the bar's middle, in the mark's own
-- units) put back on screen must sit 2 left of the name's left edge, on its
-- middle line, whatever the name's scale. PASS or FAIL lines.
-- luacheck: push ignore 111 112 113 121 122 143
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client)

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
Check(ns.QuestIconSpot ~= nil, "ns.QuestIconSpot is there")
if not ns.QuestIconSpot then return print("1 FAILED") end

-- A frame that answers where it is: its middle (x, y) and effective scale,
-- in its own units (what the game's GetCenter / GetLeft give).
local function Fake(x, y, scale, width)
	local f = CreateFrame("Frame")
	f.GetCenter = function() return x, y end
	f.GetLeft = function() return x - width / 2 end
	f.GetWidth = function() return width end
	f.GetEffectiveScale = function() return scale end
	f.GetStringWidth = function() return width end
	return f
end

-- screen = own units * the frame's effective scale.
local function Cell(label, nameScale, iconScale)
	local barScale = iconScale
	local bar = Fake(500 / barScale, 300 / barScale, barScale, 100)
	local icon = Fake(0, 0, iconScale, 20)
	icon.bar = bar
	-- The name: left edge at screen 300, middle line at screen 340.
	local width = 200
	local nameLeftScreen, nameYScreen = 300, 340
	local name = Fake((nameLeftScreen + width / 2 * nameScale) / nameScale, nameYScreen / nameScale, nameScale, width)
	local plate = { UnitFrame = CreateFrame("Frame") }
	plate.UnitFrame.name = name
	-- (Kept name, body not yet in: the mark all the way to the name.)
	local x, y = ns.QuestIconSpot(icon, plate, 0, 1, 1, 1)
	Check(x ~= nil, label .. ": a spot")
	if not x then return end
	local screenRight = 500 + x * iconScale + 10 * iconScale -- (the mark's right edge)
	local screenY = 300 + y * iconScale
	Check(math.abs(screenRight - (nameLeftScreen - 2 * iconScale)) < 0.5,
		("%s: the mark's right edge %.1f by the name's left %d"):format(label, screenRight, nameLeftScreen))
	Check(math.abs(screenY - nameYScreen) < 0.5, ("%s: on the name's line (%.1f vs %d)"):format(label, screenY, nameYScreen))
end

Cell("name at the bar's scale", 1, 1)
Cell("name 1.5x the bar's", 1.5, 1)
Cell("name 0.6x the bar's", 0.6, 1)
Cell("both off 1, name 2x", 2, 0.8)

print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
if failed > 0 then os.exit(1) end
-- luacheck: pop
