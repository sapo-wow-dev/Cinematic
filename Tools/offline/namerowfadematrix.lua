-- A names row tied to one kind of unit fading on the plates (the audit kit's
-- matrix, Tools/offline/matrix.lua; fix card
-- Tools/audits/2026-12-28-name-row-fade.md):
--   python -I Tools/offline/run.py Tools/offline/namerowfadematrix.lua [forever|retail] < /dev/null
--   python -I Tools/audit.py diff Tools/offline/namerowfadematrix.lua forever --base <ref>
-- Every tick of such a fade did every plate again; now only that kind's, and
-- none up ends the fade at once.
-- name-row-fade, in CineMode, 16 plates of seven kinds, a row turned on or
-- off, 3 s of ticks. row: whose. up: its kind's plates on screen, or none.
-- to: on or off. from: standing, or while your target's own plate fades too.
-- Each cell: the kind's names' way ("0>1"), whether they went by steps (fades)
-- or at once, and whether a refresh of every plate after each tick changed
-- any plate ("same": nothing looks different from doing them all).
-- Then, not cells: how many whole refreshes and plates each fade cost.
-- luacheck: push ignore 111 112 113 121 122 142 143 212
local client = arg and arg[1] or "forever"
local now, targetAt = 1000, nil
local plates, hiddenKind = {}, nil
local KINDS = { "Friends", "Enemies", "FriendlyMinions", "EnemyMinions", "FriendlyNPCs", "NeutralNPCs", "EnemyNPCs",
	"EnemyMinor" }
local ROW = { Friends = "Friends", Enemies = "Enemies", FriendlyMinions = "FriendlyMinions", EnemyMinions = "EnemyMinions",
	FriendlyNPCs = "FriendlyNPCs", NeutralNPCs = "NeutralNPCs", EnemyNPCs = "HostileNPCs", EnemyMinor = "HostileNPCs" }
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
end)
ns.db.followEnemyPlates, ns.db.followFriendlyPlates, ns.db.followFriendlyNPCs, ns.db.followEnemyNames, ns.db.followFriendlyNames,
	ns.db.followFriendlyNPCNames = false, false, false, false, false, false
local function Index(unit)
	if unit == "target" then return targetAt end
	if unit == "player" then return 0 end
	return tonumber(type(unit) == "string" and unit:match("^nameplate(%d+)$") or "")
end
local function Kind(unit)
	local i = Index(unit)
	return i and i > 0 and KINDS[(i - 1) % #KINDS + 1] or nil
end
UnitExists = function(unit) return Index(unit) ~= nil end
UnitIsUnit = function(a, b)
	local ia, ib = Index(a), Index(b)
	return ia ~= nil and ia == ib
end
UnitGUID = function(unit)
	local i = Index(unit)
	return i and ("Creature-0-0-0-0-" .. i .. "-0") or nil
end
UnitIsFriend = function(_, unit) local k = Kind(unit) return k ~= nil and k:find("^Friend") ~= nil end
UnitCanAttack = function(_, unit) local k = Kind(unit) return k ~= nil and k:find("^Friend") == nil end
UnitIsPlayer = function(unit) local k = Kind(unit) return k == "Friends" or k == "Enemies" end
UnitPlayerControlled = function(unit) local k = Kind(unit) return k ~= nil and k:find("Minions$") ~= nil end
UnitClassification = function(unit) return Kind(unit) == "EnemyMinor" and "minus" or "normal" end
UnitReaction = function(unit)
	local k = Kind(unit)
	return k and (k:find("^Friend") and 5 or k:find("^Neutral") and 4 or 2) or 5
end
for i = 1, 16 do
	local plate = CreateFrame("Frame")
	plate.namePlateUnitToken = "nameplate" .. i
	plate.UnitFrame = CreateFrame("Frame", nil, plate)
	plate.UnitFrame.unit = plate.namePlateUnitToken
	plates[i] = plate
end
local function Up(i) return ROW[KINDS[(i - 1) % #KINDS + 1]] ~= hiddenKind end
C_NamePlate = C_NamePlate or {}
C_NamePlate.GetNamePlates = function()
	local list = {}
	for i = 1, #plates do if Up(i) then list[#list + 1] = plates[i] end end
	return list
end
C_NamePlate.GetNamePlateForUnit = function(unit)
	local i = Index(unit)
	return i and i > 0 and Up(i) and plates[i] or nil
end
local db = ns.db
db.handlePlates = true
ns.NameTabOff = function() return false end
ns.PlateTabOff = function() return false end
for key in pairs(ns.DEFAULTS) do -- (no row up but the one a cell turns on)
	if type(key) == "string" and (key:find("^nameAlways") or key:find("^nameKeep") or key:find("^plateAlways")
		or key:find("^plateCinematic")) and type(ns.DEFAULTS[key]) == "boolean" then db[key] = false end
end
db.nameAlwaysAllNames, db.plateAlwaysYourTarget = true, true

-- What each plate shows, as last set; the work: plates set.
local shows, set = {}, 0
ns.plateFaded = function(plate, alpha, body, name)
	shows[plate] = { alpha or -1, body or -1, name or -1 }
	set = set + 1
end
local refreshAll = ns.RefreshAllPlates
local STEP = 0.03
local function Tick() now = now + STEP ns.UpdatePlates(true, STEP) end
-- (Whether every plate done again now changes any.)
local function Moved()
	local was, n = {}, set
	for i = 1, #plates do was[i] = shows[plates[i]] end
	refreshAll()
	set = n
	for i = 1, #plates do
		local a, b = was[i], shows[plates[i]]
		if Up(i) then
			for v = 1, 3 do if math.abs((a and a[v] or -9) - (b and b[v] or -9)) > 1e-9 then return true end end
		end
	end
	return false
end
local function Bump()
	if ns.BumpSettings then ns.BumpSettings() end
	ns.plates.seen.at = nil -- (as a setting's change does: the whole pass next)
end

local ROWS = { "Friends", "Enemies", "FriendlyMinions", "EnemyMinions", "FriendlyNPCs", "NeutralNPCs", "HostileNPCs" }
local cost = {}
local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "name-row-fade",
	fixed = { client = client },
	dims = {
		{ "row", ROWS },
		{ "up", { "yes", "none" } },
		{ "to", { "on", "off" } },
		{ "from", { "standing", "target" } },
	},
	cell = function(c)
		local on = c.to == "on"
		hiddenKind = c.up == "none" and c.row or nil
		targetAt = nil
		wow.Fire("PLAYER_TARGET_CHANGED")
		db["nameAlways" .. c.row] = not on
		Bump()
		for _ = 1, 150 do Tick() end
		refreshAll()
		local one
		for i = 1, #plates do if ROW[KINDS[(i - 1) % #KINDS + 1]] == c.row then one = one or plates[i] end end
		-- (As seen: the plate's own alpha times its name's share.)
		local function Name() return shows[one] and shows[one][1] * shows[one][3] or 0 end
		local start = Name()
		db["nameAlways" .. c.row] = on
		Bump()
		if c.from == "target" then
			targetAt = c.row == "Friends" and 2 or 1 -- (a plate of another kind)
			wow.Fire("PLAYER_TARGET_CHANGED")
		end
		set = 0
		local moved, steps, was, quieted = false, 0, start, false
		for i = 1, 100 do
			local before = set
			Tick()
			cost[c.up] = math.max(cost[c.up] or 0, c.from == "standing" and set - before or 0)
			if math.abs(Name() - was) > 1e-9 then steps, was = steps + 1, Name() end
			if Moved() then moved = true end
			if i > 60 and ns.plates.quiet then quieted = true end
		end
		local quiet = quieted and "" or ", never quiet"
		db["nameAlways" .. c.row] = false
		if c.up == "none" then return ("%s%s"):format(moved and "moved" or "same", quiet) end
		return ("%d>%d %s, %s%s"):format(start + 0.5, Name() + 0.5, steps > 3 and "fades" or "at once", moved and "moved" or "same", quiet)
	end,
	pins = {
		{ "up=yes to=on", "0>1 fades, same" },
		{ "up=yes to=off", "1>0 fades, same" },
		{ "up=none", "same" },
	},
})
-- (Not cells, as the old code's differ: the cost of the last ones.)
if ns.plates.MarkNameRow then
	local function Check(ok, text) print((ok and "PASS " or "FAIL ") .. text) end
	Check((cost.yes or 99) <= 16 + 4, ("a kind's own fade: at most %d plates done in a tick (16 up)"):format(cost.yes or -1))
	-- (A steady fade's tick, past the first.)
	hiddenKind, targetAt = nil, nil
	wow.Fire("PLAYER_TARGET_CHANGED")
	for _, old in ipairs({ true, false }) do
		ns.perfOld = { nameFadeAll = old or nil }
		db.nameAlwaysEnemyMinions = false
		Bump()
		for _ = 1, 150 do Tick() end
		db.nameAlwaysEnemyMinions = true
		Bump()
		Tick() Tick()
		set = 0
		for _ = 1, 10 do Tick() end
		Check(old and set >= 150 or not old and set <= 20, ("%s: %d plates done in 10 ticks of the fade"):format(
			old and "ns.perfOld.nameFadeAll" or "now", set))
	end
end
-- luacheck: pop
