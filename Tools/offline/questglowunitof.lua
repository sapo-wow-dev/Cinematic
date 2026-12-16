-- Quest object glow's two plate reads on a plate with no namePlateUnitToken
-- (Forever's: secret probe run q6b2f, unit on plate.UnitFrame.unit only),
-- offline (Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/questglowunitof.lua [forever|retail] < /dev/null
-- LockedPlate (the lock that keeps the glow on one object) must find the plate
-- by its frame's unit; UpdateHiddenSoftPlate must hold up and refresh the soft
-- target's plate by it. Both again with the field set (retail's shape): the same.
-- PASS or FAIL per check.
local client = arg and arg[1] or "forever"
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local GUIDS = { nameplate1 = "Creature-0-1-2-3-100-0", softinteract = "Creature-0-1-2-3-200-0" }
local ns = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	-- luacheck: push ignore 111 112 113 121 122
	UnitGUID = function(unit) return GUIDS[unit] end
	-- luacheck: pop
end)

local function FindUp(fn, wanted, seen)
	seen = seen or {}
	if type(fn) ~= "function" or seen[fn] then return nil end
	seen[fn] = true
	for i = 1, 200 do
		local name, value = debug.getupvalue(fn, i)
		if not name then break end
		if name == wanted then return value, fn, i end
		local found, owner, index = FindUp(value, wanted, seen)
		if found ~= nil then return found, owner, index end
	end
end
local Update = ns.UpdateQuestGlow
Check("found the glow's update", type(Update) == "function")
local LockedPlate = FindUp(Update, "LockedPlate")
local UpdateHidden = FindUp(Update, "UpdateHiddenSoftPlate")
Check("found LockedPlate and UpdateHiddenSoftPlate", type(LockedPlate) == "function" and type(UpdateHidden) == "function")
if type(LockedPlate) ~= "function" or type(UpdateHidden) ~= "function" then os.exit(1) end

local _, lockOwner, lockIndex = FindUp(LockedPlate, "lock")
debug.setupvalue(lockOwner, lockIndex, { guid = GUIDS.nameplate1, at = 0 })

local refreshed
ns.RefreshPlate = function(plate, unit) refreshed = { plate = plate, unit = unit } end
ns.Reachable = function() return true end
ns.SoftPlateHidden = function(unit) return unit == "nameplate1" end

-- luacheck: push ignore 122
for _, shape in ipairs({ "Forever (unit on the frame only)", "retail (namePlateUnitToken)" }) do
	local plate = { UnitFrame = { unit = "nameplate1" } }
	if shape:find("retail", 1, true) then plate.namePlateUnitToken = "nameplate1" end
	C_NamePlate.GetNamePlates = function() return { plate } end
	C_NamePlate.GetNamePlateForUnit = function(unit) return unit == "softinteract" and plate or nil end
	refreshed = nil
	local found, unit = LockedPlate()
	Check(shape .. ": LockedPlate finds the locked plate", found == plate and unit == "nameplate1", tostring(unit))
	UpdateHidden()
	Check(shape .. ": the soft plate is refreshed with its unit", refreshed and refreshed.plate == plate
		and refreshed.unit == "nameplate1", refreshed and tostring(refreshed.unit))
	ns.SoftPlateHidden = function() return false end
	UpdateHidden() -- (back to none, so the next shape starts clean)
	ns.SoftPlateHidden = function(unit) return unit == "nameplate1" end
end
-- luacheck: pop
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
os.exit(fails == 0 and 0 or 1)
