-- Range Vision's distance and icons on the nameplate, dragged to a spot of their own, lift over your debuffs; debuffs nudged down
-- on the Layout tab still count as over the bar (Visions/RangeMarks.lua; card Tools/audits/2026-12-30-range-free-spot.md):
--   python -I Tools/offline/run.py Tools/offline/rangefreespotmatrix.lua [forever|retail]
-- luacheck: ignore 111 112 113 121 122
RANGE_ENV_RECORD = true
local client = arg and arg[1] or "forever"
local env = dofile("Tools/offline/rangevisionenv.lua")
local Matrix = dofile("Tools/offline/matrix.lua")
local ns, wow, Run, db = env.ns, env.wow, env.Run, env.ns.db
env.EventMode()
C_Texture.GetAtlasInfo = function() return { file = "sheet", width = 40, height = 40, leftTexCoord = 0, rightTexCoord = 1, topTexCoord = 0, bottomTexCoord = 1 } end
ns.IsCineModeOn = function() return false end
db.handleRangeHint = true
ns.RangeYards.Bracket = function() return nil, 5, true end
-- Every frame's points, to work out where it really stands.
local at, plainPoint, plainClear = {}, wow.Methods.SetPoint, wow.Methods.ClearAllPoints
wow.Methods.SetPoint = function(self, point, on, to, x, y, ...)
	at[self] = at[self] or {}
	at[self][point] = { on = on, to = to, x = x or 0, y = y or 0 }
	at[self].last = at[self][point]
	return plainPoint(self, point, on, to, x, y, ...)
end
wow.Methods.ClearAllPoints = function(self, ...)
	at[self] = nil
	return plainClear(self, ...)
end
env.Target(true)
local uf = C_NamePlate.GetNamePlateForUnit("target").UnitFrame
env.Target(false)
local HALF, WIDE = 10, 120 -- (the bar: half its height, its width)
local bar = uf.healthBar
rawset(bar, "GetHeight", function() return HALF * 2 end)
rawset(bar, "GetWidth", function() return WIDE end)
rawset(bar, "GetEffectiveScale", function() return 1 end)
local function Part(name, w, h)
	local f = { name = name, w = w, h = h, hooks = {} }
	function f:GetWidth() return self.w end
	function f:GetHeight() return self.h end
	function f.IsShown() return true end
	function f.GetAlpha() return 1 end
	function f.GetEffectiveScale() return 1 end
	function f:HookScript(script, fn) self.hooks[script] = self.hooks[script] or {} table.insert(self.hooks[script], fn) end
	function f:Resize(width, height)
		self.w, self.h = width, height
		for _, fn in ipairs(self.hooks.OnSizeChanged or {}) do fn(self) end
	end
	return f
end
local auras = Part("auras", 1, 1)
auras.DebuffListFrame, auras.BuffListFrame = Part("debuffs", 0.8, 0.8), Part("buffs", 0.8, 0.8)
auras.CrowdControlListFrame = Part("crowd", 0.8, 25)
uf.AurasFrame, uf.ClassificationFrame = auras, Part("elite", 20, 20)
uf.IsShowOnlyName = function() return false end
local debuffs = auras.DebuffListFrame
local named = false -- (the name stands over the bar, 12 high)
rawset(uf.name, "IsVisible", function() return named end)
rawset(uf.name, "GetStringHeight", function() return 12 end)
local parts
ns.PlateLayoutActive = function() return parts ~= nil end
ns.PlateLayoutFor = function() return parts end
ns.PlateLayoutPart = function(layout, key) return layout and layout[key] end
ns.PlateLayoutKindOf = function() return "hostile" end
local SIZE = { none = { 0.8, 0.8 }, one = { 25, 25 }, four = { 106, 25 }, tworows = { 120, 50 } }
local function Row(which) debuffs:Resize(SIZE[which][1], SIZE[which][2]) end
local nudge = 0
local function RowTop() return HALF + debuffs.h + nudge end
-- How high a point of a frame stands off the bar's middle, from what it hangs on.
local function Height(frame, point)
	if frame == bar then return (point == "TOP" and HALF) or (point == "BOTTOM" and -HALF) or 0 end
	if frame == debuffs then return point == "TOP" and RowTop() or error("hung on the debuffs' " .. tostring(point)) end
	local p = at[frame] and at[frame][point]
	if not p then error("no " .. point .. " to work out") end
	return Height(p.on, p.to) + p.y
end
local function Up(marks, side, x, y, lands, row)
	env.Target(false)
	Run(0.5)
	env.Only()
	env.Answer(116, false)
	db.rangeLookPlate, db.rangePlaceWhenPlate = marks == "icon" and "spell" or marks == "beacon" and "beacon" or "yards", "always"
	if marks == "beacon" then db.rangePlaceWhenPlate = "out" end
	db.rangeCopyPlate2, db.rangeLookPlate2 = marks == "icon" or nil, marks == "icon" and "yards" or nil
	db.rangePlaceWhenPlate2 = "always"
	db.rangeSpotPlate, db.rangeSpotPlateX, db.rangeSpotPlateY = side, x, y
	db.rangeLookBeaconMotion = "none"
	Row(lands == "before" and row or "none")
	ns.RangeHintRefresh() ns.RangeLooksRefresh()
	env.Target(true)
	Run(0.5)
	if lands ~= "before" then Row(row) Run(0.3) end
	if lands == "gone" then Row("none") Run(0.3) end
end
-- The marks' bottom, off the middle they're hung by.
local function Down(box)
	local icon, line = box.icons[1], box.words[1]
	local up = icon and icon:IsShown()
	return up and icon.room / 2 + 4 + line.size or line.size / 2
end
local X = { left = -40, middle = 0, past = 130 }
Matrix.Run({
	name = "range-free-spot", fixed = { client = client },
	dims = { { "y", { "-30", "0", "22", "60", "110" } }, { "x", { "left", "middle", "past" } }, { "marks", { "distance", "icon" } },
		{ "row", { "none", "one", "four", "tworows" } }, { "lands", { "before", "after", "gone" } } },
	cell = function(c)
		parts, nudge = nil, 0
		local y = tonumber(c.y)
		Up(c.marks, "free", X[c.x], y, c.lands, c.row)
		local box = ns.rangeMarkBoxes.Plate
		local mid = Height(box, "CENTER")
		local bottom, half = mid - Down(box), math.max(box.words[1].size * 2, c.marks == "icon" and box.icons[1].room / 2 or 0)
		local right = -WIDE / 2 + debuffs.w
		local on = y > HALF and debuffs.h > 3 and bottom < RowTop() - 0.01 and X[c.x] - half < right and X[c.x] + half > -WIDE / 2
		local where = math.abs(mid - y) < 0.01 and "where you put it" or math.abs(bottom - RowTop() - 6) < 0.01 and "just over the debuffs"
			or ("%.1f"):format(mid)
		return where .. (on and ", ON THE DEBUFFS" or "")
	end,
	expect = function(c)
		local tall = c.lands ~= "gone" and SIZE[c.row][2] or 0
		local y = tonumber(c.y)
		-- (The distance's half height is 6.5, half as wide as 26; an icon with it reaches 30 or so down.)
		local low = y - (c.marks == "icon" and 30 or 6.5)
		local over = c.x == "left" or c.x == "middle" and c.row ~= "one"
		return tall > 3 and over and y > HALF and low < HALF + tall and "just over the debuffs" or "where you put it"
	end,
})
Matrix.Run({
	name = "range-nudged-debuffs", fixed = { client = client },
	dims = { { "marks", { "above", "dragged", "beacon" } }, { "nudge", { "0", "-1", "-10", "-20", "-40" } }, { "hung", { "game", "bar" } },
		{ "row", { "none", "four" } }, { "lands", { "before", "after" } } },
	cell = function(c)
		nudge = tonumber(c.nudge)
		parts = { debuffs = { y = nudge ~= 0 and nudge or nil, to = c.hung == "bar" and "healthBar" or nil, side = c.hung == "bar" and "aboveleft" or nil } }
		Up(c.marks == "beacon" and "beacon" or "distance", c.marks == "dragged" and "free" or "above", 0, 22, c.lands, c.row)
		local bottom, rest
		if c.marks == "beacon" then
			local rig = env.RL.Rig()
			bottom, rest = HALF + at[rig.beacon].last.y - (rig.beaconLift or 0), HALF + 4
		elseif c.marks == "above" then bottom, rest = Height(ns.rangeMarkBoxes.Plate, "BOTTOM"), HALF + 6
		else
			local box = ns.rangeMarkBoxes.Plate
			bottom, rest = Height(box, "CENTER") - Down(box), 22 - Down(box)
		end
		local on = debuffs.h > 3 and bottom < RowTop() - 0.01
		return (math.abs(bottom - rest) < 0.01 and "at rest" or "over the debuffs") .. (on and ", ON THE DEBUFFS" or "")
	end,
	expect = function(c)
		local down = tonumber(c.nudge)
		if c.row == "none" or down == -40 then return "at rest" end
		-- (Dragged to 22, its bottom is 15.5 up: 20 down, the debuffs' top at 15 is under it already.)
		if c.marks == "dragged" and down == -20 then return "at rest" end
		return "over the debuffs"
	end,
})
-- (Dragged higher: debuffs moved up on the Layout tab reach it; hung on the bar, the name over it doesn't count.)
Matrix.Run({
	name = "range-dragged-layout", fixed = { client = client },
	dims = { { "nudge", { "0", "30" } }, { "name", { "over", "in" } }, { "align", { "left", "center", "right" } }, { "x", { "left", "right" } } },
	cell = function(c)
		nudge, named = tonumber(c.nudge), c.name == "over"
		parts = { debuffs = { y = nudge, to = "healthBar", side = "aboveleft", align = c.align } }
		Up("distance", "free", c.x == "left" and -40 or 40, 50, "after", "one")
		local mid = Height(ns.rangeMarkBoxes.Plate, "CENTER")
		named = false
		return math.abs(mid - 50) < 0.01 and "where you put it" or mid > 50 and "lifted" or "LOWERED"
	end,
	expect = function(c)
		-- (One debuff in the middle is clear of a distance 40 to either side.)
		return c.nudge == "30" and c.align == c.x and "lifted" or "where you put it"
	end,
})
-- (Moved off a side with Left / right and Up / down, B332: as a dragged one, clear of the debuffs; Above always was. Where the marks
-- stand, worked out from what they hang on: their middle's height, their bottom, and their two ends, off the bar's middle.)
parts, nudge = nil, 0
local function Stands(box, side, marks)
	local p = at[box].last
	local function X(frame, to)
		if frame == bar then return to:find("LEFT") and -WIDE / 2 or to:find("RIGHT") and WIDE / 2 or 0 end
		if frame == auras.BuffListFrame then return -WIDE / 2 - 20 - 6 end -- (past the elite mark, 6 off the bar; none in it)
		local l, r = at[frame].LEFT, at[frame].RIGHT
		return (X(l.on, l.to) + l.x + X(r.on, r.to) + r.x) / 2
	end
	local function Y(frame, to)
		if frame == auras.BuffListFrame then return 0 end
		return Height(frame, to)
	end
	local x, y = at[box].LEFT and at[box].RIGHT and X(box) or X(p.on, p.to) + p.x, Y(p.on, p.to) + p.y
	local size = box.words[1].size
	local icon = marks == "icon" and box.icons[1].room or 0
	local half = math.max(icon / 2, size * 2)
	local wide = icon + size * 4 + (icon > 0 and 3 or 0)
	local tall = icon > 0 and icon + 5 + size or size
	if side == "above" then return x - half, x + half, y, y + tall / 2 end
	-- (Lifted, it's hung by its middle: the box is 1 high.)
	if side == "below" then return x - half, x + half, y - tall, y - tall / 2 end
	if side == "right" then return x, x + wide, y - math.max(icon, size) / 2, y end
	if side == "left" then return x - wide, x, y - math.max(icon, size) / 2, y end
	return x - half, x + half, y - (icon > 0 and icon / 2 + 4 + size or size / 2), y
end
local function Moved(c, row, lands)
	db.rangeSpotPlateOffX, db.rangeSpotPlateOffY = tonumber(c.x), tonumber(c.y)
	Up(c.marks, c.side, 0, 0, lands, row)
	local l, r, bottom, mid = Stands(ns.rangeMarkBoxes.Plate, c.side, c.marks)
	db.rangeSpotPlateOffX, db.rangeSpotPlateOffY = nil, nil
	return l, r, bottom, mid
end
local function OnRow(l, r, bottom, mid) return mid > HALF and bottom < RowTop() - 0.01 and l < -WIDE / 2 + debuffs.w and r > -WIDE / 2 end
Matrix.Run({
	name = "range-moved-sides", fixed = { client = client },
	dims = { { "side", { "on", "right", "left", "below", "above" } }, { "y", { "-24", "-3", "0", "24", "60" } }, { "x", { "-60", "0", "60" } },
		{ "marks", { "distance", "icon" } }, { "row", { "one", "four" } }, { "lands", { "before", "after", "gone" } } },
	cell = function(c)
		local l0, r0, b0, m0 = Moved(c, "none", "before")
		local l, r, b, m = Moved(c, c.row, c.lands)
		local on = debuffs.h > 3 and OnRow(l, r, b, m)
		local would = debuffs.h > 3 and OnRow(l0, r0, b0, m0)
		if math.abs(l - l0) > 1.01 or math.abs(r - r0) > 1.01 then return ("across %.1f"):format(l - l0) end
		local up = math.abs(b - b0) < 0.01 and "where you put it" or b >= RowTop() - 0.01 and b <= RowTop() + 6.01 + (c.side == "above" and math.max(0, tonumber(c.y)) or 0) and "over the debuffs"
			or ("%.1f"):format(b - b0)
		return up .. (on and ", ON THE DEBUFFS" or "") .. (would and "" or c.side ~= "above" and up ~= "where you put it" and ", for nothing" or "")
	end,
	expect = function(c)
		if c.lands == "gone" then return "where you put it" end
		local x, y, icon = tonumber(c.x), tonumber(c.y), c.marks == "icon"
		-- (Above goes over them wherever it was moved across, but for one down on the bar: the distance 24 down.)
		if c.side == "above" then return y == -24 and not icon and "where you put it" or "over the debuffs" end
		if y < 24 then return "where you put it" end
		-- (The icon is 26 wide, the distance 13 high and taken as 52 wide; the bar 120, one debuff 25, four 106.)
		local right = c.row == "one" and -35 or 46
		local l, r, bottom, mid
		if c.side == "on" then l, r, bottom, mid = x - 26, x + 26, y - (icon and 30 or 6.5), y
		elseif c.side == "below" then
			local tall = icon and 44 or 13
			l, r, bottom, mid = x - 26, x + 26, y - 28 - tall, y - 28 - tall / 2
		elseif c.side == "right" then l, r, bottom, mid = x + 70, x + 70 + (icon and 81 or 52), y - (icon and 13 or 6.5), y
		else l, r, bottom, mid = x - 90 - (icon and 81 or 52), x - 90, y - (icon and 13 or 6.5), y end
		return mid > 10 and bottom < 35 and l < right and r > -60 and "over the debuffs" or "where you put it"
	end,
})
