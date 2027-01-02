-- The player frame's Show in by health and power when its alpha must stay readable (ns.NO_SECRET_ALPHA: Skycoat's weather,
-- ElvUI's player frame), so the game's curve can't set it (the audit kit's matrix; card Tools/audits/2027-01-02-keep-up-readable.md):
--   python -I Tools/offline/run.py Tools/offline/keepupreadablematrix.lua [forever|retail] < /dev/null
-- kept: its alpha has to stay readable. by: what its row goes by. hidden: the game won't say the number. moving: it changed just
-- now (rest: not for a while). has: how much there is. Each cell: the frame up or hidden.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local now, fighting, hidden, main, has = 1000, false, false, "MANA", 1
local TYPES = { MANA = 0, ENERGY = 3 }
local HIDDEN = setmetatable({}, { __tostring = function() return "hidden" end })
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
end)
InCombatLockdown = function() return fighting end
UnitAffectingCombat = function() return fighting end
UnitIsDeadOrGhost = function() return false end
issecretvalue = function(v) return v == HIDDEN end
local by = "health"
local function Of(what) return hidden and HIDDEN or (what == by and has or 1) * 100 end
UnitHealth = function() return Of("health") end
UnitHealthMax = function() return 100 end
UnitPowerType = function() return TYPES[main], main end
UnitPowerMax = function(_, kind) return (kind == nil or kind == TYPES[main]) and 100 or 0 end
UnitPower = function() return Of("power") end
Enum.LuaCurveType = { Linear = 0 }
C_CurveUtil = { CreateCurve = function()
	local points = {}
	return { points = points, SetType = function() end, AddPoint = function(_, x, y) points[#points + 1] = { x, y } end }
end }
local function At(curve, value)
	local p = curve.points
	for i = 2, #p do
		if value <= p[i][1] then
			local a, b = p[i - 1], p[i]
			return a[2] + (b[2] - a[2]) * (b[1] > a[1] and (value - a[1]) / (b[1] - a[1]) or 1)
		end
	end
	return p[#p][2]
end
UnitPowerPercent = function(_, _, _, curve) return At(curve, by == "power" and has or 1) end
UnitHealthPercent = function(_, _, curve) return At(curve, by == "health" and has or 1) end
local Real = CreateFrame
CreateFrame = function(kind, ...)
	if kind ~= "StatusBar" then return Real(kind, ...) end
	local low, high, value = 0, 1, 0
	return { Hide = function() end, SetMinMaxValues = function(_, a, b) low, high = a, b end,
		SetValue = function(_, v) value = math.max(low, math.min(high, v)) end, GetValue = function() return value end }
end
-- luacheck: pop
local db = ns.db
for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
db.personalResources, db.prdKeepUp, db.fightWaitPull, db.prPowerLines = true, true, false, true
assert(ns.PersonalResourcesOn(db, "player"), "the page is off: nothing asked")
wow.Fire("PLAYER_REGEN_ENABLED") -- (the page on: your health and power are listened to again)
ns.PersonalManaShown = function() return false end
ns.AfterFightCause = function() end
local function Set(k, v) db[k] = v end
local SHOW = { off = 0, below = 0.5, notfull = 0.99, always = 1 }
local entry = { name = "PlayerFrame", group = "player", frame = {} }
dofile("Tools/offline/matrix.lua").Run({
	name = "keep-up-readable",
	fixed = { client = client },
	dims = { { "kept", { "no", "yes" } }, { "by", { "health", "mana", "energy" } }, { "show", { "off", "below", "notfull", "always" } },
		{ "hidden", { "no", "yes" } }, { "moving", { "yes", "rest" } }, { "has", { "0.3", "0.8", "1" } }, { "phase", { "fight", "out" } } },
	cell = function(c)
		ns.NO_SECRET_ALPHA.PlayerFrame = c.kept == "yes" or nil
		by, main = c.by == "health" and "health" or "power", c.by == "energy" and "ENERGY" or "MANA"
		hidden, has, fighting, db.prOwn = c.hidden == "yes", tonumber(c.has), c.phase == "fight", nil
		local share = SHOW[c.show]
		ns.SetKeepUp(Set, "prHealthPlayer", by == "health" and share or 0, 0, by == "health" and share or 0)
		ns.SetKeepUp(Set, "prPowerPlayer", by == "power" and share or 0, 0, by == "power" and share or 0)
		now = now + 100
		if c.moving == "yes" then
			if by == "health" then wow.Fire("UNIT_HEALTH", "player") else wow.Fire("UNIT_POWER_UPDATE", "player", main) end
			now = now + 0.5
		end
		if ns.KeepYourFrameUp("portraitWhenNotFull", entry, false, fighting) then return "up" end
		local spec = ns.ThresholdSecret("portraitWhenNotFull", entry)
		if not spec then return "hidden" end
		local alpha
		ns.SetThresholdSecretAlpha({ SetAlpha = function(_, a) alpha = a end }, spec)
		return alpha == nil and "unset" or alpha > 0.5 and "up" or "hidden"
	end,
	expect = function(c)
		local amount = tonumber(c.has)
		if c.show == "off" then return "hidden" end
		if c.show == "always" then return "up" end
		-- (A power's Not full has no curve: the guess from its change events, kept or not.)
		local guess = c.hidden == "yes" and (c.kept == "yes" or c.show == "notfull" and c.by ~= "health")
		if guess then return c.moving == "yes" and "up" or "hidden" end
		return amount < (c.show == "below" and 0.5 or 1) and "up" or "hidden"
	end,
})
