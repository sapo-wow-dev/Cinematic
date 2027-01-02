-- Range Vision's distance and icons over the nameplate's bar with Better Blizz Plates in, whose own debuffs stand there (B358;
-- Visions/RangeMarks.lua, Support/BetterBlizzPlates.lua; card Tools/audits/2027-01-02-range-bbp-debuffs.md):
--   python -I Tools/offline/run.py Tools/offline/rangebbpmatrix.lua [forever|retail]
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

local function Cell(c)
	named = c.name == "over"
	noTemplate = c.frame == "no template"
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
	db.rangeSpotPlate, db.rangeSpotPlateOffX, db.rangeSpotPlateOffY = c.side, 0, tonumber(c.y)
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
	local box = ns.rangeMarkBoxes.Plate
	local point = c.side == "above" and "BOTTOM" or c.side == "below" and "TOP" or c.side == "left" and "RIGHT" or c.side == "right" and "LEFT" or "CENTER"
	local y = Height(box, point)
	local drawn = c.bbp ~= "not in" and c.bbp ~= "debuffs off" and c.up ~= "none"
	local top = drawn and TopOf(buffs.bbpWanted and buffs or debuffs) or HALF
	local on = c.side == "above" and drawn and y < top - 0.01 and y > HALF
	local words = box.words[1] and box.words[1]:IsShown() and "" or ", NO DISTANCE"
	return ("%.0f off the bar's middle"):format(y) .. (on and ", ON THE DEBUFFS" or "") .. words
end
Matrix.Run({
	name = "range-bbp", fixed = { client = client },
	dims = { { "bbp", { "not in", "in", "binds late", "buffs too", "debuffs off" } }, { "side", { "above", "on", "right", "left", "below" } },
		{ "marks", { "distance", "icon" } }, { "y", { "-40", "0", "24" } }, { "name", { "in", "over" } }, { "up", { "none", "one" } },
		{ "frame", { "template", "no template" } } },
	cell = Cell,
	expect = function(c)
		local y = tonumber(c.y)
		local lift = c.name == "over" and 15 or 0 -- (its height, and the 3 it stands off)
		-- (On it, moved up over the bar: clear of their row too; rangebbpmovedmatrix.lua has the rest of the moved ones.)
		if c.side == "on" and y > HALF and c.bbp ~= "not in" and c.bbp ~= "debuffs off" and c.frame ~= "no template" then
			local tall, down = c.marks == "icon" and 44 or 13, c.marks == "icon" and 30 or 6.5
			local foot = HALF + (c.name == "over" and 22 or 4) + (c.bbp == "buffs too" and GAP or 0)
			local over = y - down - foot
			if over + tall > 0 then
				return ("%.0f off the bar's middle"):format(foot + math.max(3, over) + down + (c.up == "one" and (c.bbp == "buffs too" and 2 or 1) * CELL or 0))
			end
		end
		if c.side == "on" or c.side == "right" or c.side == "left" then return ("%.0f off the bar's middle"):format(y) end
		if c.side == "below" then return ("%.0f off the bar's middle"):format(y - HALF - 18) end
		local rest = HALF + lift + (lift > 0 and 14 or 6) + y
		local plain = c.bbp == "not in" or c.bbp == "debuffs off" or c.frame == "no template"
		-- (Moved down onto the bar: it stays there, under them. An icon with the distance is 44 high, the distance 13.)
		if y < 0 and rest - HALF + (c.marks == "icon" and 22 or 6.5) <= 0 then plain = true end
		if plain then
			local top = HALF + (c.name == "over" and 22 or 4) + CELL + (c.bbp == "buffs too" and GAP + CELL or 0)
			local on = c.bbp ~= "not in" and c.bbp ~= "debuffs off" and c.up == "one" and rest < top and rest > HALF
			return ("%.0f off the bar's middle"):format(rest) .. (on and ", ON THE DEBUFFS" or "")
		end
		local base = HALF + (c.name == "over" and 22 or 4) + (c.up == "one" and CELL or 0) + (c.bbp == "buffs too" and GAP + (c.up == "one" and CELL or 0) or 0)
		-- (3 over their row, or as high as without BBP while it's empty.)
		local foot = (c.name == "over" and 22 or 4) + (c.bbp == "buffs too" and GAP or 0)
		local off = math.max(3, rest - y - HALF - foot)
		return ("%.0f off the bar's middle"):format(base + off + math.max(y, -math.min(6, off)))
	end,
})
