-- Game reads the plates and the rule facts ask, cut (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/platereads.lua <forever|retail>
-- 2026-12-06, from the replay bench walking a busy city street (40 plates, 13 added
-- a second): (1) ns.RuleFacts read InCombatLockdown and UnitAffectingCombat, then its
-- SetTargetWords read both again in the same call, and RuleFactsNow / RowOnNow /
-- RuleFactsFor read them before calling it: now the caller's read is handed down
-- (ns.perfOld.fightRead: as before). (2) A plate's kind (PlateKind: UnitIsFriend,
-- UnitIsPlayer...) asked up to 4 times and your own plate (GetNamePlateForUnit
-- "player") twice in one PlateAlphas call: now once each (ns.perfOld.kindMemo: as
-- before). Checked: the same facts and the same plate alphas old and new, in and
-- out of a fight, for every kind of unit; fewer reads. PASS or FAIL.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install(client)
local ns = {}
for line in io.lines("Cinematic.toc") do
	line = line:gsub("\r", ""):gsub("%s*%[[^%]]*%]%s*$", "")
	if line ~= "" and not line:find("^#") then
		local chunk, loadErr = loadfile((line:gsub("\\", "/")))
		if not chunk then print("FAIL " .. line .. " doesn't compile: " .. tostring(loadErr)) end
		if chunk then
			local ok, err = pcall(chunk, "Cinematic", ns)
			if not ok then wow.Warn(line .. ": " .. tostring(err)) end
		end
	end
end
wow.Fire("ADDON_LOADED", "Cinematic")
wow.Fire("PLAYER_LOGIN")
local now = 100
GetTime = function() return now end
ns.Reachable = function() return true end

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

-- Counted reads.
local reads = {}
local function Count(name, fn)
	return function(...)
		reads[name] = (reads[name] or 0) + 1
		return fn(...)
	end
end
local fighting = false
InCombatLockdown = Count("InCombatLockdown", function() return fighting end)
UnitAffectingCombat = Count("UnitAffectingCombat", function() return fighting end)

-- Units of every kind, and their plates.
local UNITS = {
	nameplate1 = { friend = true, player = true, guid = "Player-1-0001" },
	nameplate2 = { friend = false, player = true, guid = "Player-1-0002", reaction = 2 },
	nameplate3 = { friend = true, player = false, controlled = true, guid = "Pet-0-1" },
	nameplate4 = { friend = false, player = false, controlled = true, guid = "Pet-0-2", reaction = 2 },
	nameplate5 = { friend = true, player = false, controlled = false, guid = "Creature-0-1-2-3-5", reaction = 5 },
	nameplate6 = { friend = false, player = false, controlled = false, guid = "Creature-0-1-2-3-6", reaction = 4 },
	nameplate7 = { friend = false, player = false, controlled = false, guid = "Creature-0-1-2-3-7", reaction = 2 },
}
local function U(unit) return UNITS[unit] or {} end
UnitIsFriend = Count("UnitIsFriend", function(_, unit) return U(unit).friend or false end)
UnitIsPlayer = Count("UnitIsPlayer", function(unit) return U(unit).player or false end)
UnitPlayerControlled = function(unit) return U(unit).controlled or false end
UnitReaction = function(unit) return U(unit).reaction or 4 end
UnitGUID = function(unit) return U(unit).guid end
local plates, personal = {}, { UnitFrame = {} }
for unit in pairs(UNITS) do
	plates[unit] = { UnitFrame = { unit = unit }, namePlateUnitToken = unit, IsForbidden = function() return false end }
end
C_NamePlate = C_NamePlate or {}
C_NamePlate.GetNamePlateForUnit = Count("GetNamePlateForUnit", function(unit)
	if unit == "player" then return personal end
	return plates[unit]
end)
-- luacheck: pop

-- (1) The fight read handed down.
local function Facts(fn)
	local copy = {}
	for word, value in pairs(fn()) do copy[word] = value end
	return copy
end
local function SameFacts(a, b)
	for word, value in pairs(a) do if b[word] ~= value then return false, word end end
	for word, value in pairs(b) do if a[word] ~= value then return false, word end end
	return true
end
local function Reads() return (reads.InCombatLockdown or 0) + (reads.UnitAffectingCombat or 0) end
for _, fight in ipairs({ false, true }) do
	fighting = fight
	local label = fight and "in a fight" or "out of one"
	for _, call in ipairs({ { "RuleFactsNow", function() return ns.RuleFactsNow() end },
		{ "RuleFactsFor", function() return ns.RuleFactsFor("anyFrame") end } }) do
		now = now + 1 -- (a fresh working out, then a kept one, each way)
		ns.perfOld = { fightRead = true }
		reads = {}
		local oldFull = Facts(call[2])
		local oldKept = Facts(call[2])
		local oldReads = Reads()
		now = now + 1
		ns.perfOld = nil
		reads = {}
		local newFull = Facts(call[2])
		local newKept = Facts(call[2])
		local newReads = Reads()
		local same, word = SameFacts(oldFull, newFull)
		local sameKept, wordKept = SameFacts(oldKept, newKept)
		Check(same and sameKept, ("%s, %s: the same facts old and new%s"):format(call[1], label,
			same and sameKept and "" or (" (differ: " .. tostring(word or wordKept) .. ")")))
		Check(newReads < oldReads, ("%s, %s: fight reads %d -> %d"):format(call[1], label, oldReads, newReads))
	end
end
fighting = false
-- RowOnNow: the same answer, fewer reads.
if ns.RowOnNow then
	ns.perfOld = { fightRead = true }
	reads = {}
	now = now + 1
	local old = ns.RowOnNow("ChatSay")
	local oldReads = Reads()
	ns.perfOld = nil
	reads = {}
	now = now + 1
	local new = ns.RowOnNow("ChatSay")
	Check(old == new and Reads() < oldReads, ("RowOnNow: the same answer (%s), fight reads %d -> %d"):format(
		tostring(new), oldReads, Reads()))
end

-- (2) A plate's kind and your own plate, once a PlateAlphas call. In CineMode with
-- plates forced and every Names row and Service NPCs on, where each branch asks the
-- kind: Effects' own state set through the call's upvalues (the same old and new).
local function Upvalue(fn, name)
	for i = 1, 255 do
		local n, v = debug.getupvalue(fn, i)
		if not n then return nil end
		if n == name then return v, i end
	end
end
local PlateAlphas = Upvalue(ns.PlateNameLevel, "PlateAlphas")
local Once = PlateAlphas and Upvalue(PlateAlphas, "PlateAlphasOnce")
local nameLevel = Once and Upvalue(Once, "nameLevel")
local forcedAt
if Once then
	local _, at = Upvalue(Once, "platesForced") -- (an "and" would keep one value only)
	forcedAt = at
end
Check(Once and nameLevel and forcedAt, "Effects' PlateAlphas, its name levels and plates forced found")
if forcedAt then debug.setupvalue(Once, forcedAt, true) end
for key in pairs(nameLevel or {}) do nameLevel[key] = 0.6 end
for _, key in ipairs({ "Friends", "Enemies", "FriendlyNPCs", "HostileNPCs", "NeutralNPCs", "FriendlyMinions",
	"EnemyMinions", "ServiceNPCs", "YourTarget", "YourMouseover" }) do
	if nameLevel then nameLevel[key] = 0.6 end
end
if nameLevel then nameLevel.ServiceNPCs = 0.9 end
ns.plates.level = 0.3
local function Level(unit) return { ns.PlateNameLevel(unit, plates[unit]) } end
local oldAll, newAll = {}, {}
local oldKind, newKind, oldOwn, newOwn = 0, 0, 0, 0
for unit in pairs(UNITS) do
	ns.perfOld = { kindMemo = true }
	reads = {}
	oldAll[unit] = Level(unit)
	oldKind, oldOwn = oldKind + (reads.UnitIsFriend or 0), oldOwn + (reads.GetNamePlateForUnit or 0)
	ns.perfOld = nil
	reads = {}
	newAll[unit] = Level(unit)
	newKind, newOwn = newKind + (reads.UnitIsFriend or 0), newOwn + (reads.GetNamePlateForUnit or 0)
	local a, b = oldAll[unit], newAll[unit]
	Check(a[1] == b[1] and a[2] == b[2], ("%s (%s): the same name level and text share old and new (%s, %s)"):format(
		unit, U(unit).guid, tostring(b[1]), tostring(b[2])))
end
Check(newKind == 7 and newOwn == 7 and oldKind > newKind and oldOwn > newOwn,
	("7 plates: kind reads %d -> %d, your plate asked %d -> %d (once a plate now)"):format(
	oldKind, newKind, oldOwn, newOwn))
-- Nothing kept past the call: a unit's kind changing between calls is seen.
UNITS.nameplate7.friend, UNITS.nameplate7.reaction = true, 5
local after = Level("nameplate7")
ns.perfOld = { kindMemo = true }
local afterOld = Level("nameplate7")
ns.perfOld = nil
Check(after[1] == afterOld[1] and after[2] == afterOld[2], "a unit turned friendly between calls: seen at once, as before")

print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
