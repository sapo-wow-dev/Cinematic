-- The plate marks When check, plates that can't attack you (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/platemarkskip.lua [forever|retail] < /dev/null
-- Plates/PlateParts.lua's When check (ns.plateMarkCheck.WhenTick, twice a
-- second) worked out every plate's rows while an aggro or tapped row was on:
-- most of the check in a city, ~40 friendly plates (/perf 2026-12-03). With no
-- Distance row on, only the aggro and tapped rows can change there, and
-- neither fits a unit that can't attack you: those plates are left
-- (ns.plateMarkCheck.PlainlyFriend), unless their last rows had one, and a
-- secret answer counts as attackable. Checked: the same marks shown on every
-- plate as the old code (ns.perfOld.markAggro) after each check, through
-- enemies taking and losing aggro, a mob tapped, a friend turning hostile and
-- an enemy turning friendly with its aggro mark up; the same rows (sig) on
-- every plate the new code still looks at; far fewer plates worked out; a
-- Distance row on: every plate again. PASS or FAIL.
local client = arg and arg[1] or "forever"
local now = 100
-- luacheck: push ignore 111 112 113 121 122
local SECRET = setmetatable({}, { __tostring = function() return "secret" end })
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	GetTime = function() return now end
end)
issecretvalue = function(v) return v == SECRET end
-- luacheck: pop

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
local markCheck = ns.plateMarkCheck
Check(markCheck and markCheck.WhenTick and markCheck.PlainlyFriend and markCheck.levels, "the When check found")
if not (markCheck and markCheck.levels) then return print("1 FAILED") end
local db = ns.db
db.markOrder = "target,mouseover,focus,aggro,tapped"
db.aggroMarkShow, db.tappedMarkShow = true, true
-- (The marks drawn: Enable Style, Nameplate Style and its Smart page on, as targetmarksgatematrix.lua.)
db.enabled, db.styleGeneral, db.handlePlateStyle, db.plateMarks = true, true, true, true

-- The units: can attack (true, false or SECRET), aggro on you, tapped.
local units = {}
-- luacheck: push ignore 111 112 113 121 122
UnitCanAttack = function(_, unit) local u = units[unit] return u and u.can end
UnitThreatSituation = function(_, unit) local u = units[unit] return u and (u.aggro and 3 or 0) or nil end
UnitIsTapDenied = function(unit) local u = units[unit] return u and u.tapped or false end
UnitAffectingCombat = function(unit) local u = units[unit] return u and u.aggro or false end
UnitExists = function(unit) return units[unit] ~= nil end
UnitIsUnit = function(a, b) return a == b end
-- luacheck: pop

local plates
local function Plates()
	plates = {}
	for i = 1, 12 do
		local unit = "nameplate" .. i
		local plate = CreateFrame("Frame")
		plate.namePlateUnitToken = unit
		plate.UnitFrame = CreateFrame("Frame", nil, plate)
		plate.UnitFrame.unit = unit
		plates[i] = plate
		-- 6 friendly, 2 secret, 4 enemies
		local can = true
		if i <= 6 then can = false elseif i <= 8 then can = SECRET end
		units[unit] = { can = can, aggro = false, tapped = false }
	end
end
-- luacheck: push ignore 121 122
C_NamePlate.GetNamePlates = function() return plates end
C_NamePlate.GetNamePlateForUnit = function(unit)
	for _, plate in ipairs(plates or {}) do if plate.namePlateUnitToken == unit then return plate end end
end
-- luacheck: pop
ns.Reachable = function() return true end

-- The steps: each changes the units, then a check runs.
local STEPS = {
	function() end,
	function() units.nameplate9.aggro = true end,
	function() units.nameplate10.tapped = true end,
	function() units.nameplate2.can, units.nameplate2.aggro = true, true end, -- (a friend turns hostile: a duel)
	function() units.nameplate9.aggro = false end,
	function() units.nameplate11.aggro = true end,
	function() units.nameplate11.can = false end, -- (an enemy turns friendly with its aggro mark up)
	function() units.nameplate7.aggro = true end, -- (a secret one: counts as attackable)
	function() units.nameplate3.aggro = true end, -- (a friendly unit's threat: no aggro row fits it)
}
local function Shown(plate)
	local arrow = ns.PlateMarkFrame(plate)
	return arrow and arrow:IsShown() and tostring(arrow.styled) or "-"
end
local function Sig(plate)
	local sig = markCheck.sig[plate]
	if not sig then return "none" end
	local list = {}
	for i = 1, sig.n or 0 do list[#list + 1] = tostring(sig[i]) end
	return table.concat(list, ",")
end
local function Run(old)
	Plates()
	ns.perfOld = old and { markAggro = true } or nil
	markCheck.levels.TargetArrow = 1
	local worked, changed = 0, markCheck.Changed
	markCheck.Changed = function(plate) worked = worked + 1 return changed(plate) end
	local shown, sigs, cans = {}, {}, {}
	for s, step in ipairs(STEPS) do
		step()
		now = now + 0.5
		local ok, err = pcall(markCheck.WhenTick)
		if not ok then shown[s] = "error: " .. tostring(err) end
		shown[s] = shown[s] or {}
		sigs[s], cans[s] = {}, {}
		for i, plate in ipairs(plates) do
			cans[s][i] = units["nameplate" .. i].can
			if type(shown[s]) == "table" then shown[s][i] = Shown(plate) end
			sigs[s][i] = Sig(plate)
		end
	end
	markCheck.Changed = changed
	ns.perfOld = nil
	return shown, sigs, worked, cans
end
local oldShown, oldSigs, oldWorked = Run(true)
local newShown, newSigs, newWorked, newCans = Run(false)

local differ, sigDiffer, anyMark = {}, {}, false
for s = 1, #STEPS do
	if type(newShown[s]) ~= "table" or type(oldShown[s]) ~= "table" then
		differ[#differ + 1] = ("step %d: %s / old %s"):format(s, tostring(newShown[s]), tostring(oldShown[s]))
	else
		for i = 1, #newShown[s] do
			if newShown[s][i] ~= "-" then anyMark = true end
			if newShown[s][i] ~= oldShown[s][i] then
				differ[#differ + 1] = ("step %d plate %d: %s, old %s"):format(s, i, newShown[s][i], oldShown[s][i])
			end
			-- (The rows on every plate the new code still looks at: not plainly friendly.)
			local can = newCans[s][i]
			if can ~= false and newSigs[s][i] ~= oldSigs[s][i] then
				sigDiffer[#sigDiffer + 1] = ("step %d plate %d: %s, old %s"):format(s, i, newSigs[s][i], oldSigs[s][i])
			end
		end
	end
end
Check(anyMark, "some plate shows an aggro or tapped mark (the check has something to do)")
Check(#differ == 0, "the same marks on every plate as the old code after every check: "
	.. table.concat(differ, "; ", 1, math.min(#differ, 4)))
Check(#sigDiffer == 0, "the same rows (sig) on every plate that can attack you: "
	.. table.concat(sigDiffer, "; ", 1, math.min(#sigDiffer, 4)))
Check(newWorked < oldWorked * 0.75, ("plates worked out: %d, old %d (the friendly ones left)"):format(newWorked,
	oldWorked))
-- A secret answer counts as attackable; a known no with no aggro row in its last rows is skipped.
Plates()
Check(not markCheck.PlainlyFriend(plates[7]), "a secret 'can attack': not skipped")
Check(markCheck.PlainlyFriend(plates[1]), "a plain 'can't attack': skipped")
Check(not markCheck.PlainlyFriend(plates[10]), "an enemy: not skipped")
-- A Distance row on: every plate looked at again (moving has no event).
local distanceRow
for _, kind in ipairs({ "aggroIn28", "npcEnemyIn28", "allIn28" }) do
	if ns.MarkRowValid(kind) and select(4, ns.MarkRowBase(kind)) then distanceRow = kind break end
end
if distanceRow then
	db.markOrder = "target,mouseover,focus,aggro,tapped," .. distanceRow
	db[distanceRow .. "MarkShow"] = true
	local _, _, withDistance = Run(false)
	local _, _, oldDistance = Run(true)
	Check(withDistance == oldDistance, ("a Distance row on (%s): every plate looked at, %d (old %d)"):format(
		distanceRow, withDistance, oldDistance))
else
	Check(false, "a Distance row id found")
end

print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
