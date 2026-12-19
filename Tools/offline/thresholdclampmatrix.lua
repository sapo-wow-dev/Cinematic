-- Health and mana both secret, the game taking or refusing the clamp that
-- picks the higher (the audit kit's matrix; fix card
-- Tools/audits/2026-12-19-threshold-clamp-refused.md):
--   python -I Tools/offline/run.py Tools/offline/thresholdclampmatrix.lua [forever|retail] < /dev/null
-- Each cell: the alpha UI/PersonalResources.lua's ns.SetThresholdSecretAlpha
-- gives a frame ("unset": none).
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function() end)
local health, mana, refused = 1, 1, false
-- (The curves as their two ends: 1 under the share, 0 at it.)
C_CurveUtil = { CreateCurve = function()
	return { SetType = function() end, AddPoint = function() end }
end }
Enum.LuaCurveType = { Linear = 0 }
UnitHealthPercent = function() return health end
UnitPowerPercent = function() return mana end
local real = CreateFrame
CreateFrame = function(kind, ...)
	if kind ~= "StatusBar" then return real(kind, ...) end
	local low, high, value
	return { Hide = function() end,
		SetMinMaxValues = function(_, a, b)
			if refused then error("refused") end
			low, high = a, b
		end,
		SetValue = function(_, v) value = math.max(low, math.min(high, v)) end,
		GetValue = function() return value end }
end

local VALUES = { ["0"] = 0, half = 0.5, ["1"] = 1 }
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "threshold-clamp",
	fixed = { client = client },
	dims = {
		{ "clamp", { "taken", "refused" } },
		{ "spec", { "both", "health", "power" } },
		{ "health", { "0", "half", "1" } },
		{ "mana", { "0", "half", "1" } },
	},
	cell = function(c)
		refused = c.clamp == "refused"
		health, mana = VALUES[c.health], VALUES[c.mana]
		local spec = { share = 0.9, range = 0, floor = 0 }
		if c.spec ~= "power" then spec.health = true end
		if c.spec ~= "health" then spec.powerType, spec.powerShare = 0, 0.9 end
		local alpha
		ns.SetThresholdSecretAlpha({ SetAlpha = function(_, a) alpha = a end }, spec)
		return alpha == nil and "unset" or tostring(alpha)
	end,
	expect = function(c)
		local h, m = VALUES[c.health], VALUES[c.mana]
		if c.spec == "power" then return tostring(m) end
		if c.spec == "health" or c.clamp == "refused" then return tostring(h) end
		return tostring(math.max(h, m))
	end,
})
-- luacheck: pop
