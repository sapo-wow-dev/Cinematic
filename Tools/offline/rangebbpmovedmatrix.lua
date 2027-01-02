-- Range Vision's distance and icons dragged, or moved off their side, over the nameplate's bar with Better Blizz Plates in,
-- whose own debuffs stand there (Visions/RangeMarks.lua's FreeRow; card Tools/audits/2027-01-02-range-bbp-moved.md;
-- unmoved, and Above: rangebbpmatrix.lua):
--   python -I Tools/offline/run.py Tools/offline/rangebbpmovedmatrix.lua [forever|retail]
-- As in the game (run q6422): BBP's row gives a secret size, and only a frame made with the game's template may hang on it.
-- luacheck: ignore 111 112 113 121 122 143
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
local SECRET = setmetatable({}, { __tostring = function() return "secret" end })
issecretvalue = function(value) return rawequal(value, SECRET) end

-- The game's rule about who may hang on BBP's rows, and every frame's points.
local allowed, theirs, noTemplate = {}, {}, false
local plainCreate = CreateFrame
CreateFrame = function(kind, name, parent, template)
	if template == "DisableUntrustedLayoutScriptsTemplate" and noTemplate then error("Couldn't find inherited node") end
	local frame = plainCreate(kind, name, parent, template)
	if template == "DisableUntrustedLayoutScriptsTemplate" then allowed[frame] = true end
	return frame
end
local at, plainPoint, plainClear = {}, wow.Methods.SetPoint, wow.Methods.ClearAllPoints
wow.Methods.SetPoint = function(self, point, on, to, x, y, ...)
	if theirs[on] and not (allowed[self] or theirs[self]) then error("Anchoring disallowed as dependent object would inherit forbidden aspects") end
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
local HALF, CELL, GAP = 10, 20, 4
local bar = uf.healthBar
rawset(bar, "GetHeight", function() return HALF * 2 end)
rawset(bar, "GetWidth", function() return 120 end)
rawset(bar, "GetEffectiveScale", function() return 1 end)
local function Part(h)
	local f = { h = h }
	function f:GetWidth() return self.h end
	function f:GetHeight() return self.h end
	function f.IsShown() return true end
	function f.GetAlpha() return 1 end
	function f.GetEffectiveScale() return 1 end
	function f.HookScript() end
	return f
end
-- (The game's own row, empty: BBP turned its debuffs off.)
local auras = Part(1)
auras.DebuffListFrame, auras.BuffListFrame, auras.CrowdControlListFrame = Part(0.8), Part(0.8), Part(0.8)
uf.AurasFrame, uf.ClassificationFrame = auras, Part(20)
uf.IsShowOnlyName = function() return false end
local named = false -- (the name stands over the bar, 12 high; else it's in it)
rawset(uf.name, "IsVisible", function() return named end)
rawset(uf.name, "GetStringHeight", function() return 12 end)
ns.PlateLayoutActive = function() return false end

-- BBP's rows: the debuffs over the bar, its buffs over them.
local function Row(key)
	local row = { tall = 0, bbpApplied = { [key] = { cellH = CELL } }, bbpWanted = true }
	function row.GetHeight() return SECRET end
	function row.GetWidth() return SECRET end
	function row.IsShown() return true end
	function row.GetEffectiveScale() return 1 end
	theirs[row] = true
	return row
end
local debuffs, buffs = Row("Mine"), Row("Magic")
buffs.bbpRelTo, buffs.bbpY = debuffs, GAP
local set = { debuffs = debuffs, buffrow = buffs }
local function TopOf(row) return row == debuffs and HALF + debuffs.bbpY + debuffs.tall or HALF + debuffs.bbpY + debuffs.tall + GAP + buffs.tall end
local function Height(frame, point)
	if frame == bar then return point == "TOP" and HALF or point == "BOTTOM" and -HALF or 0 end
	if frame == uf.ClassificationFrame or frame == auras.BuffListFrame then return 0 end -- (level with the bar)
	if theirs[frame] then return point == "TOP" and TopOf(frame) or error("hung on their row's " .. tostring(point)) end
	local p = at[frame] and (at[frame][point] or at[frame].last)
	if not p then error("no " .. point .. " to work out") end
	return Height(p.on, p.to) + p.y
end
_G.BetterBlizzPlatesDB = { enableNameplateAuraCustomisation = true }
_G.BBP = { PlaceTargetIndicator = function() end, PositionFriendIndicator = function() end, BindNameplateAuras = function() end }
local hooks = {}
local timed = ns.TimedHook
ns.TimedHook = function(file, object, method, fn)
	if object == _G.BBP then hooks[method] = fn return end
	return timed(file, object, method, fn)
end
wow.Fire("ADDON_LOADED", "BetterBlizzPlates")
local own = ns.PlateOwnDebuffs -- (nil in the code before the fix)

-- Where a player put what the marks hang by, over the bar's middle.
local function Put(c) return c.side == "below" and tonumber(c.y) - HALF - 18 or tonumber(c.y) end
-- How tall they are (an icon 26, 5 between, the distance 13; on the right and left side by side), and how far of it is down
-- from what they hang by.
local function Tall(c)
	if c.marks == "distance" then return 13 end
	return (c.side == "right" or c.side == "left") and 26 or 44
end
local function Down(c)
	if c.side == "below" or c.marks == "distance" or c.side == "right" or c.side == "left" then return c.side == "below" and Tall(c) or Tall(c) / 2 end
	return 30
end
-- What's right: BBP's rows clear while they'd reach them; over an empty one where they were put, 3 over it at least (whether a
-- debuff is up is the game's secret). On the bar or under the rows, beside them, over a line of each, no such rows: where put.
local function Expect(c)
	local own = c.bbp == "in" or c.bbp == "binds late" or c.bbp == "buffs too"
	local low = Put(c) - Down(c)
	local foot = HALF + (c.name == "over" and 22 or 4) + (c.bbp == "buffs too" and GAP or 0)
	local top = foot + (c.bbp == "buffs too" and 2 or 1) * CELL
	local onBar = Put(c) - (c.side == "below" and Down(c) / 2 or 0) <= HALF
	if not own or c.across == "beside" or low >= top then return "where it was put" end
	local hits = low < top and low + Tall(c) > HALF + (c.name == "over" and 22 or 4)
	if onBar then return c.up == "one" and hits and "ON THE DEBUFFS" or "where it was put" end
	if low + Tall(c) <= foot then return c.up == "one" and hits and "ON THE DEBUFFS" or "where it was put" end
	return (c.up == "one" or low < foot + 3) and "higher, clear" or "where it was put"
end
local function Cell(c)
	named = c.name == "over"
	-- (Without BBP: nothing of its own on the plate, and nothing set up.)
	ns.PlateOwnDebuffs = c.bbp ~= "not in" and own or nil
	BetterBlizzPlatesDB.enableNameplateAuraCustomisation = c.bbp ~= "debuffs off"
	debuffs.bbpY = named and 22 or 4
	debuffs.tall, buffs.tall = 0, 0
	buffs.bbpWanted = c.bbp == "buffs too"
	uf.bbpAuraSet = c.bbp ~= "not in" and c.bbp ~= "binds late" and set or nil
	env.Target(false)
	Run(0.5)
	env.Only()
	env.Answer(116, false)
	ns.rangeMarkBoxes.Plate = nil -- (made afresh: of the kind this cell's client has)
	db.rangeLookPlate, db.rangePlaceWhenPlate = c.marks == "icon" and "spell" or "yards", "always"
	db.rangeCopyPlate2, db.rangeLookPlate2 = c.marks == "icon" or nil, c.marks == "icon" and "yards" or nil
	db.rangePlaceWhenPlate2 = "always"
	db.rangeSpotPlate = c.side
	-- (Right and Left start past the bar's end: pulled in over it, or left there.)
	local past = c.side == "right" or c.side == "left"
	local x = c.across == "over" and (c.side == "right" and -90 or c.side == "left" and 90 or 0) or not past and 200 or 0
	db.rangeSpotPlateOffX, db.rangeSpotPlateOffY = x, tonumber(c.y)
	db.rangeSpotPlateX, db.rangeSpotPlateY = x, tonumber(c.y)
	ns.RangeHintRefresh() ns.RangeLooksRefresh()
	env.Target(true)
	Run(0.5)
	if c.bbp == "binds late" then
		uf.bbpAuraSet = set
		if hooks.BindNameplateAuras then hooks.BindNameplateAuras("nameplate1", uf) end
	end
	-- (A line of debuffs lands: nothing of ours hears it.)
	debuffs.tall = c.up == "none" and 0 or CELL
	buffs.tall = c.bbp == "buffs too" and c.up ~= "none" and CELL or 0
	-- (What the player sees: where their bottom and top are, over the bar's middle, by how far they reach.)
	local box = ns.rangeMarkBoxes.Plate
	local point = c.side == "below" and "TOP" or c.side == "left" and "RIGHT" or c.side == "right" and "LEFT" or "CENTER"
	local low = Height(box, at[box][point] and point or "CENTER") - box.down
	local high = low + Tall(c)
	local drawn = (c.bbp == "in" or c.bbp == "binds late" or c.bbp == "buffs too") and c.up == "one"
	local from, to = HALF + debuffs.bbpY, TopOf(buffs.bbpWanted and buffs or debuffs)
	local put = Put(c) - box.down
	local words = box.words[1] and box.words[1]:IsShown() and "" or ", NO DISTANCE"
	if drawn and c.across == "over" and low < to - 0.01 and high > from + 0.01 then return "ON THE DEBUFFS" .. words end
	return (math.abs(low - put) < 0.01 and "where it was put" or low > put and "higher, clear" or "LOWER") .. words
end
Matrix.Run({
	name = "range-bbp-moved", fixed = { client = client },
	dims = { { "bbp", { "not in", "in", "binds late", "buffs too", "debuffs off" } }, { "side", { "free", "on", "right", "left", "below" } },
		{ "marks", { "distance", "icon" } }, { "y", { "0", "24", "60", "90" } }, { "across", { "over", "beside" } }, { "name", { "in", "over" } },
		{ "up", { "none", "one" } } },
	cell = Cell, expect = Expect,
})
