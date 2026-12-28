-- Range Vision's beacon and arrows clear the nameplate's own icons, and follow the Layout tab (Visions/RangeLooks.lua's Hang;
-- card Tools/audits/2026-12-28-range-plate-looks.md), offline:
--   python -I Tools/offline/run.py Tools/offline/rangeplatelooksmatrix.lua [forever|retail]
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
ns.RangeYards.Bracket = function() return 35, 40, true end
local at, plainPoint = {}, wow.Methods.SetPoint
wow.Methods.SetPoint = function(self, point, on, to, x, y, ...)
	at[self] = { point = point, on = on, to = to, x = x or 0, y = y or 0 }
	return plainPoint(self, point, on, to, x, y, ...)
end
env.Target(true)
local uf = C_NamePlate.GetNamePlateForUnit("target").UnitFrame
env.Target(false)
local function Part(name, w, h)
	local f = { name = name, w = w, h = h, shown = true, hooks = {} }
	function f:GetWidth() return self.w end
	function f:GetHeight() return self.h end
	function f:IsShown() return self.shown end
	function f.GetAlpha() return 1 end
	function f.GetEffectiveScale() return 1 end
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
uf.IsShowOnlyName = function() return false end
local stunned = auras.LossOfControlFrame.AuraItemFrame
local function Refresh() ns.RangeHintRefresh() ns.RangeLooksRefresh() end
local function Empty()
	auras.DebuffListFrame:Resize(0.8, 0.8) auras.BuffListFrame:Resize(0.8, 0.8) auras.CrowdControlListFrame:Resize(0.8, 25)
	stunned.shown = false stunned:Fire("OnHide")
end
local function Land(what)
	if what == "debuff" then auras.DebuffListFrame:Resize(25, 25)
	elseif what == "tworows" then auras.DebuffListFrame:Resize(150, 50)
	elseif what == "crowd" then auras.CrowdControlListFrame:Resize(25, 25)
	elseif what == "stun" then stunned.shown = true stunned:Fire("OnShow")
	elseif what == "buff" then auras.BuffListFrame:Resize(25, 25) end
end
local function Up(look, marks)
	env.Target(false)
	Run(1)
	env.Only()
	env.Answer(116, false)
	db.rangeLookPlate, db.rangePlaceWhenPlate = look, "out"
	db.rangeCopyPlate2, db.rangeLookPlate2, db.rangePlaceWhenPlate2 = marks ~= "none" or nil, marks ~= "none" and "yards" or nil, "always"
	db.rangeSpotPlate = marks ~= "none" and marks or nil
	db.rangeLookBeaconMotion = "none"
	Refresh()
end
Matrix.Run({
	name = "range-beacon-debuffs", fixed = { client = client },
	dims = { { "marks", { "none", "right", "above" } }, { "row", { "none", "debuff", "tworows", "crowd" } }, { "lands", { "before", "after", "gone" } } },
	cell = function(c)
		Empty()
		Up("beacon", c.marks)
		if c.lands == "before" then Land(c.row) end
		env.Target(true)
		Run(1)
		if c.lands ~= "before" then Land(c.row) Run(1) end
		if c.lands == "gone" then Empty() Run(1) end
		local y = at[env.RL.Rig().beacon].y - (env.RL.Rig().beaconLift or 0)
		local tall = c.lands ~= "gone" and (c.row == "debuff" and 25 or c.row == "tworows" and 50) or 0
		return ("%d over the name, %s"):format(y, y >= tall and "clear" or "ON THE DEBUFFS")
	end,
	expect = function(c)
		local tall = c.lands ~= "gone" and (c.row == "debuff" and 25 or c.row == "tworows" and 50) or 0
		-- (Over the distance there, which clears the debuffs itself.)
		if c.marks == "above" then return ("%d over the name, clear"):format(tall > 0 and 20 + tall or 28) end
		return ("%d over the name, clear"):format(4 + tall)
	end,
})
Matrix.Run({
	name = "range-arrows-rows", fixed = { client = client },
	dims = { { "row", { "none", "crowd", "stun", "buff", "debuff" } }, { "lands", { "before", "after", "gone" } } },
	cell = function(c)
		Empty()
		Up("arrows", "none")
		if c.lands == "before" then Land(c.row) end
		env.Target(true)
		Run(2)
		if c.lands ~= "before" then Land(c.row) Run(1) end
		if c.lands == "gone" then Empty() Run(1) end
		local rig = env.RL.Rig()
		local l, r = at[rig.ends[1]], at[rig.ends[2]]
		local function On(p) return p.on == rig.plate and "the bar" or p.on and p.on.name or "?" end
		return ("left past %s, right past %s"):format(On(l), On(r))
	end,
	expect = function(c)
		local row = c.lands ~= "gone" and c.row or "none"
		return ("left past buffs, right past %s"):format(row == "crowd" and "crowd" or row == "stun" and "stun" or "the bar")
	end,
})
local nameIn = false
ns.PlateLayoutActive = function() return nameIn end
ns.PlateLayoutFor = function() return {} end
ns.PlateLayoutKindOf = function() return "hostile" end
ns.PlateLayoutPart = function(_, key) return nameIn and key == "name" and { inbar = true } or nil end
rawset(uf.name, "GetStringHeight", function() return 12 end)
rawset(uf.name, "IsVisible", function() return true end)
Matrix.Run({
	name = "range-looks-layout", fixed = { client = client },
	dims = { { "marks", { "none", "above" } }, { "turned", { "on", "off" } }, { "how", { "while-up", "before" } } },
	cell = function(c)
		Empty()
		nameIn = c.turned == "off"
		Up("beacon", c.marks)
		if c.how == "before" then nameIn = c.turned == "on" end
		env.Target(true)
		Run(1)
		if c.how == "while-up" then
			nameIn = c.turned == "on"
			ns.RangePlateMoved()
			Run(0.5)
		end
		return ("the name's room: %d"):format(env.RL.Rig().beaconLift or 0)
	end,
	pins = { { "turned=on", "the name's room: 0" }, { "turned=off", "the name's room: 15" } },
})
