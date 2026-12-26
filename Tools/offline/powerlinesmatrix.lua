-- What keeps your player frame and resource bars up, by every resource, amount, phase and saved setting (the audit
-- kit's matrix; 2026-12-26, a number for each resource):
--   python -I Tools/offline/run.py Tools/offline/powerlinesmatrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/powerlinesmatrix.lua --base bda94b27
-- A player from before, nothing changed since: every cell the same on the old code and the new.
-- After the cells: the new lines' own numbers.
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local now, fighting, hidden = 1000, false, false
local main, amounts, most = "MANA", {}, {}
local TYPES = { MANA = 0, RAGE = 1, FOCUS = 2, ENERGY = 3, MAELSTROM = 11 }
local HIDDEN = setmetatable({}, { __tostring = function() return "hidden" end })
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
end)
InCombatLockdown = function() return fighting end
UnitAffectingCombat = function() return fighting end
UnitIsDeadOrGhost = function() return false end
issecretvalue = function(v) return v == HIDDEN end
UnitHealth = function() return 100 end
UnitHealthMax = function() return 100 end
local function Name(kind)
	if kind == nil then return main end
	for name, id in pairs(TYPES) do if id == kind then return name end end
end
UnitPowerType = function() return TYPES[main], main end
UnitPowerMax = function(_, kind) return most[Name(kind)] or 0 end
UnitPower = function(_, kind)
	if hidden then return HIDDEN end
	return (amounts[Name(kind)] or 0) * (most[Name(kind)] or 0)
end
Enum.LuaCurveType = { Linear = 0 }
C_CurveUtil = { CreateCurve = function()
	local points = {}
	return { points = points, SetType = function() end, AddPoint = function(_, x, y) points[#points + 1] = { x, y } end }
end }
UnitPowerPercent = function(_, kind, _, curve)
	local value, p = amounts[Name(kind)] or 0, curve.points
	for i = 2, #p do
		if value <= p[i][1] then
			local a, b = p[i - 1], p[i]
			return a[2] + (b[2] - a[2]) * (b[1] > a[1] and (value - a[1]) / (b[1] - a[1]) or 1)
		end
	end
	return p[#p][2]
end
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
db.personalResources, db.prdKeepUp, db.fightWaitPull = true, true, false
assert(ns.PersonalResourcesOn(db, "player") and ns.PersonalResourcesOn(db, "prd"), "the page is off: nothing asked")
db.prPowerLines = false -- (a player from before: Migrations.lua)
local function Set(k, v) db[k] = v end
for _, key in ipairs({ "prHealthPlayer", "prHealthPrd" }) do ns.SetKeepUp(Set, key, 0, 0, 0) end -- (only the powers: health alone kept it up in fights)
local manaBar = false
ns.PersonalManaShown = function() return manaBar end
local after = false
ns.AfterFightCause = function() if after then return "fight", 1 end end
local ROWS = { player = { "portraitWhenNotFull", "PlayerFrame", "prPowerPlayer" }, power = { "prdWhenNotFull", "CinematicPersonalPower", "prPowerPrd" },
	mana = { "prdWhenNotFull", "CinematicPersonalMana", "prPowerMana" } }
local SAVED = { usual = { 1, 0.99, 0.5 }, off = { 0, 0, 0 }, low = { 0.3, 0.3, 0.3 }, full = { 0.99, 0.99, 0.99 } }
local function Ask(row, entryName)
	local how = ROWS[row]
	local entry = { name = entryName or how[2], group = row == "power" and "prdpower" or row == "mana" and "prdmana" or "player", frame = {} }
	if ns.KeepYourFrameUp(how[1], entry, after, fighting) then return "up" end
	local spec = ns.ThresholdSecret(how[1], entry)
	if not spec then return "hidden" end
	local alpha
	ns.SetThresholdSecretAlpha({ SetAlpha = function(_, a) alpha = a end }, spec)
	return alpha == nil and "unset" or alpha > 0.5 and "up" or "hidden"
end
local function Setup(c)
	main, hidden, manaBar = c.power, c.hidden == "yes", c.manabar == "yes"
	fighting, after = c.phase == "fight", c.phase == "after"
	for name in pairs(TYPES) do amounts[name], most[name] = 0, 0 end
	most[main] = 100
	if c.power ~= "RAGE" then most.MANA = 100 end
	amounts.MANA = tonumber(c.mana)
	amounts[main] = tonumber(c.has)
	now = now + 100
end
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "power-lines",
	fixed = { client = client },
	dims = {
		{ "row", { "player", "power", "mana" } },
		{ "power", { "MANA", "ENERGY", "RAGE", "MAELSTROM" } },
		{ "has", { "0", "0.2", "0.4", "0.9", "1" } },
		{ "mana", { "0.2", "1" } },
		{ "saved", { "usual", "off", "low", "full" } },
		{ "phase", { "fight", "after", "out" } },
		{ "drain", { "yes", "no" } },
		{ "manabar", { "yes", "no" } },
		{ "hidden", { "no", "yes" } },
	},
	cell = function(c)
		Setup(c)
		db.prOwn = nil
		db.drainWhenNotEmpty = c.drain == "yes"
		for _, how in pairs(ROWS) do ns.SetKeepUp(function(k, v) db[k] = v end, how[3], unpack(SAVED[c.saved])) end
		return Ask(c.row)
	end,
})
if not ns.SetPowerLine then return end -- (the old code: only the cells)
local fails = 0
local function Check(ok, text) if not ok then fails = fails + 1 print("FAIL " .. text) end end
local function At(power, has, mana, phase, hide)
	Setup({ power = power, has = has, mana = mana or 1, phase = phase or "out", hidden = hide and "yes" or "no", manabar = "no" })
	return Ask("player")
end
local function Start()
	db.prOwn, db.drainWhenNotEmpty, db.prPowerLines = nil, true, false
	ns.SetKeepUp(function(k, v) db[k] = v end, "prPowerPlayer", 1, 0.99, 0.5)
end
for _, hide in ipairs({ false, true }) do
	local say = hide and " (hidden)" or ""
	Start()
	Check(At("MAELSTROM", 0.1, 1, "out", hide) == (hide and "hidden" or "up"), "a player from before, at rest: as it was" .. say)
	db.prPowerLines = true
	Check(At("MAELSTROM", 0, 1, "out", hide) == "hidden" and At("MAELSTROM", 0.1, 1, "out", hide) == "up", "over 0%: any" .. say)
	db.prPowerLines = false
	main = "MAELSTROM"
	ns.SetPowerLine(db, "prPowerPlayer", "MAELSTROM", 3, 0.4) -- (over 60%)
	Check(At("MAELSTROM", 0.5, 1, "out", hide) == "hidden" and At("MAELSTROM", 0.7, 1, "out", hide) == "up", "over 60%" .. say)
	Check(At("MAELSTROM", 0.5, 1, "after", hide) == "up" and At("MAELSTROM", 0, 1, "fight", hide) == "up", "its other two as they were" .. say)
	Check(At("RAGE", 0.1, 1, "out", hide) == (hide and "hidden" or "up") and At("ENERGY", 0.4, 1, "out", hide) == "up", "the others untouched" .. say)
	Check(At("MAELSTROM", 0, 0.2, "out", hide) == "hidden", "mana beside it doesn't count for a player from before" .. say)
	db.prPowerLines = true
	Check(At("MAELSTROM", 0, 0.2, "out", hide) == "up" and At("MAELSTROM", 0, 0.8, "out", hide) == "hidden", "and does for a new one" .. say)
	Check(At("RAGE", 0, 0.2, "out", hide) == "hidden", "no mana at all: nothing" .. say)
	db.prPowerLines = false
	main = "MAELSTROM"
	ns.SetPowerLine(db, "prPowerPlayer", "MANA", 3, 0.3)
	Check(At("MAELSTROM", 0, 0.2, "out", hide) == "up" and At("MAELSTROM", 0, 0.4, "out", hide) == "hidden", "its own mana number" .. say)
	Check(At("MAELSTROM", 0.7, 0.9, "out", hide) == "up", "either one is enough" .. say)
	-- (A profile or choice writes the row: it counts again.)
	ns.SetKeepUp(function(k, v) db[k] = v end, "prPowerPlayer", 0, 0, 0)
	Check(At("MAELSTROM", 1, 0.1, "out", hide) == "hidden" and At("MAELSTROM", 1, 0.1, "fight", hide) == "hidden", "the row turned off: off" .. say)
end
Start()
main = "RAGE"
ns.SetPowerLine(db, "prPowerPlayer", "RAGE", 3, 0)
ns.PowerRowFightOff(db, "prPowerPlayer")
Check(At("RAGE", 0.5, 1, "fight") == "hidden" and At("MAELSTROM", 0.5, 1, "fight") == "hidden", "In combat off: for every resource")
Check(At("RAGE", 0.5) == "hidden" and At("MAELSTROM", 0.5) == "up" and At("RAGE", 0.5, 1, "after") == "up", "and their own numbers stay")
-- Garbage: nothing kept a pass.
Setup({ power = "MAELSTROM", has = 0.5, mana = 0.5, phase = "out", hidden = "no" })
local entry = { name = "PlayerFrame", group = "player", frame = {} }
for _ = 1, 10 do ns.KeepYourFrameUp("portraitWhenNotFull", entry, false, false) end
collectgarbage() collectgarbage("stop")
local before = collectgarbage("count")
for _ = 1, 1000 do ns.KeepYourFrameUp("portraitWhenNotFull", entry, false, false) end
local kb = collectgarbage("count") - before
collectgarbage("restart")
Check(kb < 1, ("garbage: %.2f KB in 1000 passes"):format(kb))
print(fails == 0 and "PASS own numbers" or "FAIL " .. fails)
if fails > 0 then os.exit(1) end
