-- Range Vision's marks on the nameplate go past the plate's own icons (Visions/RangeMarks.lua's PlateRow): over your debuffs,
-- past crowd control on the right, past the marker, elite mark and buffs on the left; where they were with none up.
--   python -I Tools/offline/run.py Tools/offline/rangeplaterows.lua [forever|retail]
-- luacheck: ignore 111 112 113 121 122
RANGE_ENV_RECORD = true
local env = dofile("Tools/offline/rangevisionenv.lua")
local ns, Run, db = env.ns, env.Run, env.ns.db
local failed, passed = 0, 0
local function Check(ok, text)
	if ok then passed = passed + 1 else failed = failed + 1 print("FAIL " .. text) end
end
env.Only()
for _, key in pairs(ns.RANGE_KEEP_KEY) do db[key] = 0 end
env.Answer(133, true) env.Answer(116, true) env.Answer(2136, true)
env.Target(true)
local plate = C_NamePlate.GetNamePlateForUnit("target")
env.Target(false)
local uf = plate.UnitFrame

-- A frame of the plate: its size, shown, alpha and scale as set, its scripts' hooks run by hand.
local function Part(name, w, h)
	local f = { name = name, w = w, h = h, shown = true, alpha = 1, scale = 1, hooks = {}, asked = 0 }
	function f:GetWidth() self.asked = self.asked + 1 return self.w end
	function f:GetHeight() self.asked = self.asked + 1 return self.h end
	function f:IsShown() return self.shown end
	function f:GetAlpha() return self.alpha end
	function f:GetEffectiveScale() return self.scale end
	function f:HookScript(script, fn) self.hooks[script] = self.hooks[script] or {} table.insert(self.hooks[script], fn) end
	function f:Fire(script) for _, fn in ipairs(self.hooks[script] or {}) do fn(self) end end
	function f:Resize(width, height) self.w, self.h = width, height self:Fire("OnSizeChanged") end
	return f
end
local auras = Part("auras")
auras.DebuffListFrame, auras.BuffListFrame = Part("debuffs", 0.8, 0.8), Part("buffs", 0.8, 0.8)
auras.CrowdControlListFrame, auras.LossOfControlFrame = Part("crowd", 0.8, 25), Part("stun", 30, 30)
auras.LossOfControlFrame.AuraItemFrame = Part("stunicon", 30, 30)
auras.LossOfControlFrame.AuraItemFrame.shown = false
uf.AurasFrame, uf.ClassificationFrame = auras, Part("elite", 20, 20)
local debuffs, buffs, crowd, stun = auras.DebuffListFrame, auras.BuffListFrame, auras.CrowdControlListFrame, auras.LossOfControlFrame

db.rangeLookPlate, db.rangePlaceWhenPlate = "yards", "always"
db.rangePlaceSpellPlateMAGE = 133
uf.IsShowOnlyName = function() return false end
ns.RangeYards.Bracket = function() return nil, 5, true end
local function Refresh() ns.RangeHintRefresh() ns.RangeLooksRefresh() ns.RangeMarksRefresh() end
local points, places = {}, 0
local function Spy()
	local box = ns.rangeMarkBoxes.Plate
	if not box or box.spied then return box end
	box.spied = true
	rawset(box, "ClearAllPoints", function() points, places = {}, places + 1 end)
	rawset(box, "SetPoint", function(_, point, to, rel, x, y) points[point] = { to = to, rel = rel, x = x or 0, y = y or 0 } end)
	rawset(box, "GetEffectiveScale", function() return 1 end)
	return box
end
local function On(point, to) return points[point] and points[point].to == to and points[point] or nil end
local function Side(side)
	db.rangeSpotPlate = side
	Refresh()
	env.Target(false)
	Run(0.1)
	env.Target(true)
	Run(0.3)
end
Side("above")
Check(Spy() ~= nil, "the distance's box on the plate")
Side("on") Side("above")
local bar = uf.healthBar
local box = ns.rangeMarkBoxes.Plate
Check(box.words[1] and rawget(box.words[1].text, "_text") == "< 5 yd", "the short words: " .. tostring(box.words[1] and rawget(box.words[1].text, "_text")))

-- Above.
local plain = On("BOTTOM", bar)
Check(plain, "above, no debuff: on the bar, as before")
local rest = plain and plain.y
local up0 = ns.rangeMarksUp or 0
debuffs:Resize(31.7, 31.7)
local p = On("BOTTOM", debuffs)
Check(p and p.rel == "TOP" and p.y == 6, "above, a debuff lands: on the debuffs' row")
Check(On("LEFT", bar) and On("RIGHT", bar), "above, a debuff: still over the bar's middle")
Check((ns.rangeMarksUp or 0) > up0 + 15, ("the beacon goes over it all (%s, was %s)"):format(tostring(ns.rangeMarksUp), tostring(up0)))
local was = places
debuffs:Resize(63, 31.7)
Check(places == was, "a second debuff in the row: nothing placed again")
debuffs:Resize(63, 63)
Check(On("BOTTOM", debuffs) ~= nil, "a second row of debuffs: still on it")
debuffs:Resize(0.8, 0.8)
Check(On("BOTTOM", bar) and points.BOTTOM.y == rest and not points.LEFT, "the debuffs gone: back where it was")
Check((ns.rangeMarksUp or 0) == up0, "the beacon too")
debuffs.w, debuffs.h, debuffs.scale = 31.7, 31.7, 0.5
Side("above")
Check(On("BOTTOM", debuffs) ~= nil, "a new target with debuffs on it already: on their row")
debuffs.scale = 1
-- (Crowd control in the middle, bigger than the row.)
local crowdHigh
ns.PlateCrowdHeight = function() return crowdHigh end
crowdHigh = 43.7
ns.RangePlateCrowd(auras)
Check(On("BOTTOM", debuffs) and math.abs(points.BOTTOM.y - 18) < 0.01, "crowd control centered: higher by what it stands over the row (" .. tostring(points.BOTTOM and points.BOTTOM.y) .. ")")
crowdHigh = nil
ns.RangePlateCrowd(auras)
Check(On("BOTTOM", debuffs) and points.BOTTOM.y == 6, "crowd control gone: down again")
-- (Hidden, by its alpha or outright; the game hiding the answer.)
debuffs.alpha = 0 Side("above")
Check(On("BOTTOM", bar), "debuffs hidden on the plate: as with none")
debuffs.alpha, debuffs.shown = 1, false Side("above")
Check(On("BOTTOM", bar), "debuffs turned off in the game: as with none")
debuffs.shown = true
local SECRET = 31.75
local oldSecret = issecretvalue
issecretvalue = function(v) return v == SECRET or oldSecret and oldSecret(v) or false end
debuffs.h = SECRET
local okS, err = pcall(Side, "above")
Check(okS and On("BOTTOM", debuffs), "the row's height kept secret: on the row, no error " .. tostring(err))
debuffs.h, issecretvalue = 31.7, oldSecret
-- (The Layout tab.)
local parts
ns.PlateLayoutActive = function() return parts ~= nil end
ns.PlateLayoutFor = function() return parts end
ns.PlateLayoutPart = function(layout, key) return layout and layout[key] end
ns.PlateLayoutKindOf = function() return "hostile" end
for _, each in ipairs({
	{ { to = "cast", side = "below" }, false, "hung under the cast bar" }, { { y = -40 }, false, "moved down" },
	{ { y = 12, x = 30 }, true, "nudged up" }, { { to = "health", side = "aboveleft" }, true, "name in the bar" },
	{ { align = "center", to = "healthBar", gap = 5, side = "aboveleft" }, true, "as Name in bar hangs them (run q9251)" },
	{ { scale = 1.5 }, true, "sized" }, { { align = "right" }, true, "lined up right" } }) do
	parts = { debuffs = each[1] }
	Side("above")
	Check((On("BOTTOM", debuffs) ~= nil) == each[2], "debuffs " .. each[3])
end
parts = nil

-- Right.
Side("right")
Check(On("LEFT", bar) and points.LEFT.x == 10, "right, none up: past the bar, as before")
crowd:Resize(31, 25)
Check(On("LEFT", crowd) and points.LEFT.rel == "RIGHT", "right, crowd control lands: past it")
crowd:Resize(0.8, 25)
Check(On("LEFT", bar) and points.LEFT.x == 10, "right, crowd control gone: back")
stun.AuraItemFrame.shown = true stun.AuraItemFrame:Fire("OnShow")
Check(On("LEFT", stun), "right, a stunned player: past the icon")
stun.AuraItemFrame.shown = false stun.AuraItemFrame:Fire("OnHide")
Check(On("LEFT", bar), "right, the stun over: back")
for _, each in ipairs({ { { crowd = { center = true } }, "crowd control in the middle" }, { { crowd = { to = "name", side = "above" } }, "crowd control hung elsewhere" },
	{ { level = { to = "name", side = "left" } }, "the level box moved" } }) do
	parts = each[1]
	crowd.w = 31
	Side("right")
	Check(On("LEFT", bar) ~= nil, "right, " .. each[2] .. ": past the bar")
end
parts, crowd.w = { level = { to = "health", side = "inright", gap = 2, scale = 0.85 } }, 31
Side("right")
Check(On("LEFT", crowd) ~= nil, "right, the level box inside the bar: past crowd control still")
parts, crowd.w = nil, 0.8

-- Left.
Side("left")
Check(On("RIGHT", buffs) and points.RIGHT.rel == "LEFT", "left: past the buffs")
buffs.shown = false Side("left")
Check(On("RIGHT", uf.ClassificationFrame) and points.RIGHT.x == -10, "left, buffs turned off: past the elite mark")
buffs.shown = true
parts = { marker = { to = "name", side = "above" } } Side("left")
Check(On("RIGHT", bar) and points.RIGHT.x == -10, "left, the marker moved: past the bar")
parts = { marker = { to = "health", side = "inleft", gap = 2, scale = 0.8 } } Side("left")
Check(On("RIGHT", buffs) ~= nil, "left, the marker inside the bar: past the buffs still")
parts = nil
-- (Every frame the pages hang a part on: known here. A new one fails this till it's thought of.)
do
	local known = { health = true, healthBar = true, name = true }
	for _, path in ipairs({ "Plates/PlateLayoutPage.lua", "Plates/PlateQuickPage.lua" }) do
		local file = io.open(path, "r")
		local text = file and file:read("*a") or ""
		if file then file:close() end
		for to in text:gmatch("[%s{]to = \"(%a+)\"") do Check(known[to], path .. ": hangs a part on " .. to .. ", unknown to Range Vision's marks") end
	end
end
-- (Below, on and a spot of your own: untouched.)
for _, side in ipairs({ "below", "on", "free" }) do
	Side(side)
	Check(On(side == "below" and "TOP" or "CENTER", bar) ~= nil, side .. ": on the bar, as before")
	debuffs:Resize(31.7, 31.7)
	Check(On(side == "below" and "TOP" or "CENTER", bar) ~= nil, side .. ", a debuff: still")
end
-- (Hooked once a frame, however many targets; no garbage as rows change without moving anything.)
Check(#debuffs.hooks.OnSizeChanged == 1 and #crowd.hooks.OnSizeChanged == 1, "each row hooked once")
Side("above")
collectgarbage() collectgarbage("stop")
local before = collectgarbage("count")
for i = 1, 1000 do debuffs.w = 30 + i % 2 debuffs:Fire("OnSizeChanged") end
local made = collectgarbage("count") - before
collectgarbage("restart")
Check(made < 5, ("1000 changes in the row: %.1f KB"):format(made))
plate.UnitFrame.AurasFrame = nil
Side("above")
Check(On("BOTTOM", bar), "a plate with no aura rows: the bar")
-- (The other ends of the words, and between.)
local Y = ns.RangeYards
Check(Y.Words(40, nil, true) == "> 40 yd" and Y.Words(5, 10, true) == "5–10 yd" and Y.Words(nil, nil, false) == nil, "over the longest, between two, unknown")
print(failed == 0 and ("%d checks, all passed"):format(passed) or failed .. " FAILED, " .. passed .. " passed")
if failed > 0 then os.exit(1) end
