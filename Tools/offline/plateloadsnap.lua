-- Nameplates on the first CineMode pass after a load (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/plateloadsnap.lua [forever|retail] < /dev/null
-- A login or /reload in CineMode faded the plates over the fade time, redoing every plate each
-- step (22 times, 59 ms, the login recording of 2026-12-27). Now they go where the settings
-- put them at once, for CineMode's first second (ns.plates.snapUntil), once a load. The old way: ns.perfOld.plateLoadFade.
-- Per case and per settings: how far each plate is from its settled alpha after one pass, the full
-- refreshes till settled, and the settled alphas themselves, old against new. PASS or FAIL.
local client = arg and arg[1] or "forever"
local now = 1000
local targetAt, mouseAt = nil, nil
local plates = {}
local getAll = 0
local fight = false
-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return fight end
	UnitAffectingCombat = function() return fight end
end)
local function Index(unit)
	if unit == "target" then return targetAt end
	if unit == "mouseover" then return mouseAt end
	if unit == "player" then return 0 end
	return tonumber(type(unit) == "string" and unit:match("^nameplate(%d+)$") or "")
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
UnitIsFriend = function() return true end
UnitCanAttack = function() return false end
UnitIsPlayer = function(unit) local i = Index(unit) return i ~= nil and i % 2 == 0 end
UnitReaction = function() return 5 end
for i = 1, 40 do
	local plate = CreateFrame("Frame")
	plate.namePlateUnitToken = "nameplate" .. i
	plate.UnitFrame = CreateFrame("Frame", nil, plate)
	plate.UnitFrame.unit = plate.namePlateUnitToken
	plates[i] = plate
end
C_NamePlate = C_NamePlate or {}
C_NamePlate.GetNamePlates = function()
	getAll = getAll + 1
	local list = {}
	for i = 1, #plates do list[i] = plates[i] end
	return list
end
C_NamePlate.GetNamePlateForUnit = function(unit)
	local i = Index(unit)
	return i and plates[i] or nil
end
-- luacheck: pop


local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
local alpha = {}
local SetPlateAlpha = ns.SetPlateAlpha
ns.SetPlateAlpha = function(plate, a, ...)
	alpha[plate] = a
	return SetPlateAlpha(plate, a, ...)
end
local db = ns.db
ns.GetPlayerSpeed = function() return 0 end -- (the stand-in has none: the load event stopped at it)
local stopped = 0 -- (load events that errored partway)
db.handlePlates = true
ns.perfOld = ns.perfOld or {}
local STEP = 0.05
local function Tick(cine) now = now + STEP ns.UpdatePlates(cine, STEP) end
local function Alphas()
	local out = {}
	for i = 1, #plates do out[i] = alpha[plates[i]] or 1 end
	return out
end
local function Far(a, b)
	local worst = 0
	for i = 1, #plates do worst = math.max(worst, math.abs(a[i] - b[i])) end
	return worst
end
local LOADS = { login = { true, false }, reload = { false, true }, zone = { false, false } }
-- One start: out of CineMode and settled, then the load (or none), then CineMode.
local function Start(case, old)
	ns.perfOld.plateLoadFade = old or nil
	fight = false
	ns.plates.snapUntil, ns.plates.snapping = nil, nil
	for _ = 1, 120 do Tick(false) end
	fight = case == "in a fight"
	local load = LOADS[case] or (case ~= "toggle" and LOADS.reload)
	if load then
		local before = #wow.warnings
		wow.Fire("PLAYER_ENTERING_WORLD", load[1], load[2])
		for i = before + 1, #wow.warnings do
			if wow.warnings[i]:find("Core.lua", 1, true) then
				stopped = stopped + 1
				if stopped == 1 then print(wow.warnings[i]) end
			end
		end
	end
	if case == "slow load" then
		now = now + 20
		wow.Fire("LOADING_SCREEN_DISABLED")
	elseif case == "late" then
		now = now + 20
	elseif case == "fight after" then
		wow.Fire("PLAYER_REGEN_DISABLED")
	end
	fight = false
	local up = Alphas()
	getAll = 0
	Tick(true)
	local first = Alphas()
	for _ = 1, 120 do Tick(true) end
	local settled = Alphas()
	return Far(first, settled), getAll, settled, Far(up, settled)
end
local SETS = {
	{ "defaults", {} },
	{ "every row kept up", { all = true } },
	{ "every row off", { none = true } },
	{ "no fade time", { fadeOutTime = 0, fadeInTime = 0 } },
	{ "long fade", { fadeOutTime = 5, fadeInTime = 5 } },
}
local SNAPS = { login = true, reload = true, ["slow load"] = true }
local moved = 0
for _, set in ipairs(SETS) do
	local kept = {}
	local function Put(key, value) if kept[key] == nil then kept[key] = { db[key] } end db[key] = value end
	for key, value in pairs(set[2]) do
		if key == "all" or key == "none" then
			for name, now_ in pairs(db) do
				if type(name) == "string" and name:find("^plateAlways") and type(now_) == "boolean" then
					kept[name] = { now_ }
				end
			end
			for name in pairs(kept) do db[name] = key == "all" end
		else
			Put(key, value)
		end
	end
	if ns.BumpSettings then ns.BumpSettings() end
	for _, case in ipairs({ "login", "reload", "slow load", "toggle", "zone", "in a fight", "fight after", "late" }) do
		local oldFar, oldAll, oldEnd, oldMoved = Start(case, true)
		local newFar, newAll, newEnd = Start(case, false)
		moved = math.max(moved, oldMoved)
		local text = ("%s, %s: off by %.2f after a pass (old %.2f), %d full refreshes (old %d)")
			:format(set[1], case, newFar, oldFar, newAll, oldAll)
		Check(Far(oldEnd, newEnd) < 1e-9, text .. ", ends the same")
		if SNAPS[case] then
			Check(newFar < 1e-9 and newAll <= oldAll, "  there in one pass")
		else
			Check(math.abs(newFar - oldFar) < 1e-9 and newAll == oldAll, "  fades as before")
		end
		-- (Once: CineMode off and on again fades.)
		if SNAPS[case] then
			for _ = 1, 120 do Tick(false) end
			local up = Alphas()
			Tick(true)
			if Far(up, newEnd) > 0.5 and db.fadeOutTime > 0 then
				Check(Far(Alphas(), newEnd) > 0.5, "  and the next time on fades")
			end
		end
	end
	for key, value in pairs(kept) do db[key] = value[1] end
	if ns.BumpSettings then ns.BumpSettings() end
end
-- Something still arriving with the load: rows that come on n seconds after CineMode's first pass.
local always = {}
for name, value in pairs(db) do
	if type(name) == "string" and name:find("^plateAlways") and type(value) == "boolean" then always[name] = value end
end
local function Rows(on)
	for name, value in pairs(always) do
		if on == nil then db[name] = value else db[name] = on end
	end
	ns.BumpSettings()
end
local function Late(after, old)
	Rows(false)
	Start("toggle", old)
	for _ = 1, 120 do Tick(false) end
	wow.Fire("PLAYER_ENTERING_WORLD", false, true)
	Tick(true)
	for _ = 1, math.floor(after / STEP + 0.5) do Tick(true) end
	Rows(true)
	local before = Alphas()
	getAll = 0
	Tick(true)
	local first = Alphas()
	for _ = 1, 120 do Tick(true) end
	local settled = Alphas()
	Rows(nil)
	return Far(first, settled), getAll, Far(before, settled)
end
local soonFar, soonAll, soonMoved = Late(0.2, false)
local soonFarOld, soonAllOld = Late(0.2, true)
local laterFar, laterAll = Late(2, false)
Check(soonMoved > 0.5 and soonFar < 1e-9 and soonAll * 4 < soonAllOld,
	("rows on 0.2 s after: there in one pass, off by %.2f (old %.2f), %d full refreshes (old %d)")
	:format(soonFar, soonFarOld, soonAll, soonAllOld))
Check(laterFar > 0.5 and laterAll > 20, ("rows on 2 s after: fades (off by %.2f, %d full refreshes)"):format(laterFar, laterAll))
-- CineMode off and on again inside that second: fades.
ns.perfOld.plateLoadFade = nil
for _ = 1, 120 do Tick(false) end
wow.Fire("PLAYER_ENTERING_WORLD", false, true)
for _ = 1, 3 do Tick(true) end
for _ = 1, 10 do Tick(false) end
getAll = 0
for _ = 1, 60 do Tick(true) end
Check(ns.plates.snapUntil == nil and getAll > 8, ("CineMode off and on inside the second: fades (%d full refreshes)"):format(getAll))
-- What had them all redone is counted by name while profiling only.
local counted = {}
local profileCount, profiling = ns.ProfileCount, ns.profiling
ns.ProfileCount = function(what) counted[what] = (counted[what] or 0) + 1 end
ns.plates.Moved("row", "QuestMobs")
Check(next(counted) == nil, "not profiling: nothing counted")
ns.profiling = true
ns.plates.Moved("row", "QuestMobs")
Check(counted["plates all redone: row QuestMobs"] == 1, "profiling: counted by its name")
ns.ProfileCount, ns.profiling = profileCount, profiling
Check(stopped == 0, "every load event ran to its end")
Check(moved > 0.5, ("the plates did move (%.2f): not a test of nothing"):format(moved))
print(failed == 0 and "ALL PASS" or failed .. " FAILED")
os.exit(failed == 0 and 0 or 1)
