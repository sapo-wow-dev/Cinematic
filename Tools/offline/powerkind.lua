-- After a fight, only the power you're showing counts as "still recovering"
-- (Frames.lua's PowerCounts(kind), support case 2026-12-07): where health and
-- power are secret (Forever, out of fights too) IsPlayerRecovering goes by the
-- change events, and a cat druid's hidden mana events held it 42 s where its
-- energy gave 15 (run qfd23, rule forever.unitpower.update-kind-readable).
--   python -I Tools/offline/run.py Tools/offline/powerkind.lua [forever|retail] < /dev/null
-- Each case: power events of one kind, then whether the player still counts
-- as recovering 2.5 s after the last one (window 3 s, no recent cast).
local client = arg and arg[1] or "forever"
local SECRET = setmetatable({}, { __tostring = function() return "<secret>" end })
local now = 100
local shown = { 3, "ENERGY" }
local function Install()
	-- luacheck: push ignore 111 112 113 121 122
	GetTime = function() return now end
	issecretvalue = function(v) return v == SECRET end
	UnitHealth = function() return SECRET end
	UnitHealthMax = function() return SECRET end
	UnitPower = function() return SECRET end
	UnitPowerMax = function() return SECRET end
	UnitPowerType = function() return shown[1], shown[2] end
	UnitAffectingCombat = function() return false end
	UnitIsDeadOrGhost = function() return false end
	-- luacheck: pop
end
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", Install)

local fails = 0
local function Check(label, ok, got)
	if not ok then fails = fails + 1 end
	print(("%s %s%s"):format(ok and "PASS" or "FAIL", label, ok and "" or ("  (got " .. tostring(got) .. ")")))
end
local function Power(kind, at)
	now = at
	wow.Fire("UNIT_POWER_UPDATE", "player", kind)
end
local function RecoveringAt(at)
	now = at
	return ns.IsPlayerRecovering()
end

-- Cat Form: energy coming back counts.
shown[1], shown[2] = 3, "ENERGY"
Power("ENERGY", 100)
local r = RecoveringAt(101)
Check("cat form: an ENERGY event counts (recovering 1 s after)", r == true, r)
-- Energy full (quiet since 100), the hidden mana still coming back.
Power("MANA", 110)
Power("MANA", 112)
r = RecoveringAt(112.5)
Check("cat form: MANA events don't count (energy quiet 12.5 s: not recovering)", r == false, r)
-- A kind the game hides: counts, as before the fix.
Power(SECRET, 120)
r = RecoveringAt(121)
Check("a secret power kind still counts", r == true, r)
-- Caster form: mana is the shown power, so its events count.
shown[1], shown[2] = 0, "MANA"
Power("MANA", 130)
r = RecoveringAt(131)
Check("caster form: a MANA event counts", r == true, r)
-- Bear Form: rage is empty at rest, its events never count.
shown[1], shown[2] = 1, "RAGE"
Power("RAGE", 140)
r = RecoveringAt(141)
Check("bear form: a RAGE event doesn't count (last counted 11 s ago)", r == false, r)
-- No kind given (an old client's event): counts, as before.
shown[1], shown[2] = 3, "ENERGY"
Power(nil, 150)
r = RecoveringAt(151)
Check("an event with no kind counts", r == true, r)

print(fails == 0 and "OK" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
