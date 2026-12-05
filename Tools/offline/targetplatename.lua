-- Your target's plate shown whole by Your target's Nameplates row: its kind's
-- Names row (Enemies...) never holds the name-only look on it, so the plate
-- fades in whole with the game's name, no name of ours shown at the click
-- and handed over 0.6 s later (run q2689, the user 2026-12-05: an enemy
-- player's name "shows up right away" though a rule shows nameplates).
--   python -I Tools/offline/run.py Tools/offline/targetplatename.lua [forever|retail] < /dev/null
-- luacheck: push ignore 111 112 113 121 122 212
local client = arg and arg[1] or "forever"
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc")
local now = 1000
GetTime = function() return now end
InCombatLockdown = function() return false end
UnitAffectingCombat = function() return false end

local function Upvalue(fn, name)
	for i = 1, 300 do
		local n, v = debug.getupvalue(fn, i)
		if not n then return nil end
		if n == name then return v, i end
	end
end
local PlateAlphas = Upvalue(ns.DescribePlateNameKept, "PlateAlphas")
local nameLevel = Upvalue(ns.DescribePlateNameKept, "nameLevel")
local targeted, plateRow, body = false, false, 0
local function Set(name, value)
	local _, at = Upvalue(PlateAlphas, name)
	assert(at, "no upvalue " .. name)
	debug.setupvalue(PlateAlphas, at, value)
end
Set("platesForced", true)
Set("PlateAlpha", function() return body end)
Set("PlateKind", function() return "Enemies" end)
Set("IsTarget", function() return targeted end)
Set("PersonalPlate", function() return nil end)
Set("AlwaysShownTarget", function() return plateRow end)
ns.TargetNameRow = function() return "TargetEnemyPlayer" end
ns.HasTarget = function() return true end
ns.db.frameRules = ns.db.frameRules or {}
local plate = CreateFrame("Frame")
plate.UnitFrame = CreateFrame("Frame")

local fails = 0
local function Check(label, want, got)
	local ok = math.abs(want - got) < 0.001
	print(("%s %s: want %.2f, got %.2f"):format(ok and "PASS" or "FAIL", label, want, got))
	if not ok then fails = fails + 1 end
end
local function NameShare()
	local alpha, b, name = PlateAlphas("nameplate1", plate)
	return name or 0, alpha, b
end

nameLevel.Enemies, nameLevel.YourTarget, nameLevel.YourMouseover, nameLevel.ServiceNPCs = 1, 1, 0, 0
for _, old in ipairs({ false, true }) do
	ns.plateTargetNameOld = old or nil
	local way = old and "old way" or "fixed"
	-- Not your target: the Enemies row keeps its name up.
	targeted, plateRow, body = false, true, 0
	Check(way .. ": an enemy player not targeted keeps its name", 1, (NameShare()))
	-- Your target, its plate row showing it, the plate fading in (body 0.2).
	targeted, body = true, 0.2
	local name, alpha = NameShare()
	Check(way .. ": your target, plate row on: no name-only look", old and 1 or 0, name)
	Check(way .. ": your target, plate row on: the plate at its fade", old and 1 or 0.2, alpha)
	-- Your target, no plate row: its name kept, as before.
	plateRow, body = false, 0
	Check(way .. ": your target, no plate row: its name kept", 1, (NameShare()))
end
ns.plateTargetNameOld = nil
print(fails == 0 and "ALL PASS" or ("%d FAIL"):format(fails))
if fails > 0 then os.exit(1) end
-- luacheck: pop
