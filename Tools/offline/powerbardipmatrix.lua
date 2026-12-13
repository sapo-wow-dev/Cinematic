-- The personal resource display's power bars faded with your power secret (WoW Forever), every state (the audit
-- kit's matrix, fix card Tools/audits/2026-12-13-power-bars-dip.md):
--   python -I Tools/offline/run.py Tools/offline/powerbardipmatrix.lua < /dev/null
-- The real frames pass in CineMode, 60 frames a second, power a strict stand-in secret (secretease.lua's).
-- Your power under or over the bars' Keep up share x what moves them: a fight starting, a fight ending, your
-- power crossing the share while they're out, the game's display switched off. Each cell: what the bar does on
-- screen over the next seconds. "dips": it went down and came back up, though it was up before and after.
-- luacheck: push ignore 111 112 113 121 122 212
local Matrix = dofile("Tools/offline/matrix.lua")
local now, power, fighting = 100, 1, false
local display, bar
local shown = true
local function Refuse() error("a secret was used", 2) end
local SECRET = { __add = Refuse, __sub = Refuse, __mul = Refuse, __div = Refuse, __unm = Refuse, __lt = Refuse,
	__le = Refuse, __concat = Refuse, __tostring = Refuse, __len = Refuse }
local function Secret(value) return setmetatable({ value = value }, SECRET) end
local function IsSecret(value) return type(value) == "table" and getmetatable(value) == SECRET end
local function Open(value) if IsSecret(value) then return rawget(value, "value") end return value end

local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return fighting end
	UnitAffectingCombat = function() return fighting end
	MouseIsOver = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitIsDead = function() return false end
	UnitIsGhost = function() return false end
	GetMouseFoci = function() return {} end
	ChatEdit_GetActiveWindow = function() return nil end
	UnitExists = function() return false end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
	issecretvalue = IsSecret
	UnitHealth = function() return 1000 end
	UnitHealthMax = function() return 1000 end
	UnitPower = function() return Secret(power * 100) end
	UnitPowerMax = function() return 100 end
	UnitPowerType = function() return 0, "MANA" end
	Enum.LuaCurveType = { Linear = 0 }
	C_CurveUtil = { CreateCurve = function()
		local points = {}
		return { points = points, SetType = function() end,
			AddPoint = function(_, x, y) points[#points + 1] = { x, y } end }
	end }
	UnitPowerPercent = function(_, _, _, curve)
		local p = curve.points
		for i = 2, #p do
			if power <= p[i][1] then
				local a, b = p[i - 1], p[i]
				local t = b[1] > a[1] and (power - a[1]) / (b[1] - a[1]) or 1
				return Secret(a[2] + (b[2] - a[2]) * t)
			end
		end
		return Secret(p[#p][2])
	end
	local Was = GetCVar
	GetCVar = function(name, ...) if name == "nameplateShowSelf" then return shown and "1" or "0" end return Was(name, ...) end
	GetCVarBool = function(name) return GetCVar(name) == "1" end
	display = CreateFrame("Frame", "PersonalResourceDisplayFrame", UIParent)
	for _, key in ipairs({ "UnitFrame", "healthBar", "HealthBarsContainer", "AlternatePowerBar", "ClassFrameContainer",
		"powerBar", "classPowerBar" }) do display[key] = false end
	rawset(_G, "NamePlateDriverFrame", false)
	bar = CreateFrame("StatusBar", nil, display)
	bar.GetParent = function() return display end
	bar.SetAlpha = function(self, alpha) self.testAlpha = alpha end
	bar.GetAlpha = function(self) return self.testAlpha or 1 end
	display.PowerBar = bar
end)
local Create = CreateFrame
CreateFrame = function(kind, ...)
	local frame = Create(kind, ...)
	if kind == "StatusBar" then
		local low, high, value, secret = 0, 1, 0, false
		local function Keep() value = math.max(low, math.min(high, value)) end
		frame.SetMinMaxValues = function(_, a, b)
			secret = secret or IsSecret(a) or IsSecret(b)
			low, high = Open(a), Open(b)
			Keep()
		end
		frame.SetValue = function(_, v) secret = secret or IsSecret(v); value = Open(v); Keep() end
		frame.GetValue = function() return secret and Secret(value) or value end
	end
	return frame
end
local db = ns.db
ns.MarkChatHolders = function() end
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end
ns.ChatCamImmersive = function() return false end
Minimap.GetZoom = function() return 0 end
Minimap.SetZoom = function() end
Minimap.GetZoomLevels = function() return 3 end


for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
db.personalResources, db.prdKeepUp = true, true
db.cineShow = db.cineShow or {}
db.cineShow.prdpower, db.cineShow.prd = false, false
db.fadeOutTime, db.fadeInTime, db.combatFadeInTime, db.calmTime = 1.5, 0.5, 0.2, 1
-- (In fights always, out of them only under 50%.)
ns.SetKeepUp(function(k, v) db[k] = v end, "prHealthPrd", 0, 0, 0)
ns.SetKeepUp(function(k, v) db[k] = v end, "prPowerPrd", 1, 0.5, 0.5)
ns.BumpSettings()
ns.BuildManagedList()
local entry
for _, each in ipairs(ns.managed) do if each.name == "CinematicPersonalPower" then entry = each end end
assert(entry, "the power bars' row is managed")
local drivers = {}
local function Frame(pass)
	now = now + 1 / 60
	if pass then ns.UpdateFrames(true, 1 / 15) end
	if entry.ease then
		for _, each in ipairs(wow.frames) do
			local fn = each._scripts and each._scripts.OnUpdate
			if fn and drivers[each] == nil then
				drivers[each] = false
				for i = 1, 40 do
					local name = debug.getupvalue(fn, i)
					if not name then break end
					if name == "eased" then drivers[each] = true end
				end
			end
			if drivers[each] and each:IsShown() then fn(each, 1 / 60) end
		end
	end
	return Open(bar:GetAlpha())
end
local function Run(seconds)
	local list = {}
	for i = 1, seconds * 60 do list[i] = Frame(i % 4 == 1) end
	return list
end
local function Fight(on)
	fighting = on
	wow.Fire(on and "PLAYER_REGEN_DISABLED" or "PLAYER_REGEN_ENABLED")
end
local function Power(value)
	power = value
	wow.Fire("UNIT_POWER_UPDATE", "player", "MANA")
	wow.Fire("UNIT_POWER_FREQUENT", "player", "MANA")
end
local function Said(list, from)
	local low, jump, was = 1, 0, from
	for _, alpha in ipairs(list) do
		low, jump, was = math.min(low, alpha), math.max(jump, math.abs(alpha - was)), alpha
	end
	local up, ends = from > 0.98, was > 0.98
	if up and ends then return low > 0.98 and "stays up" or "dips" end
	if not up and not ends then return "stays out" end
	return (ends and "comes up" or "goes out") .. (jump > 0.4 and " at once" or "")
end
Matrix.Run({
	name = "power-bars-dip",
	dims = { { "power", { "under", "over" } }, { "move", { "fight-starts", "fight-ends", "power-crosses", "display-off" } } },
	cell = function(c)
		shown = true
		wow.Fire("CVAR_UPDATE", "nameplateShowSelf", "1")
		Power(c.power == "under" and 0.3 or 1)
		Fight(c.move == "fight-ends")
		Run(8)
		local from = Open(bar:GetAlpha())
		if c.move == "fight-starts" then Fight(true)
		elseif c.move == "fight-ends" then Fight(false)
		elseif c.move == "power-crosses" then Power(c.power == "under" and 1 or 0.3)
		else
			shown = false
			wow.Fire("CVAR_UPDATE", "nameplateShowSelf", "0")
			Run(3)
			return "let go: " .. tostring(Open(bar:GetAlpha())) .. (ns.SecretEased(entry) and ", still easing" or "")
		end
		return Said(Run(8), from)
	end,
	pins = {
		{ "power=under move=fight-starts", "stays up" },
		{ "power=under move=fight-ends", "stays up" },
		{ "power=over move=fight-starts", "comes up" },
		{ "power=over move=fight-ends", "goes out" },
		{ "power=under move=power-crosses", "goes out" },
		{ "power=over move=power-crosses", "comes up" },
		{ "move=display-off", "let go: 1" },
	},
})
-- luacheck: pop
