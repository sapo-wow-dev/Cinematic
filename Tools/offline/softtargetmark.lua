-- The Soft target row (Plates/PlateParts.lua's ns.softMark, Nameplates > Style > Soft target), offline:
--   python -I Tools/offline/run.py Tools/offline/softtargetmark.lua [forever|retail] < /dev/null
-- Off by default: not in the order, no events, no mark. On (its switch on the page: platepage.lua smart): in the order
-- under Target, its events on, a gold chevron. The plate keeps it HOLD (1.5 s) after the game drops the soft
-- target; a new one takes it at once; one timer however much it flickers; never on your target; let go at
-- once when dead, with no plate or its plate gone; only the old and new plates drawn again. PASS or FAIL.
local client = arg and arg[1] or "forever"
local now, timers = 100, {}
-- luacheck: push ignore 111 112 113 121 122
local ns, wow = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function()
	GetTime = function() return now end
	C_Timer.After = function(wait, fn) timers[#timers + 1] = { at = now + wait, fn = fn } end
end)
local units, soft, target, plates, dead = {}, nil, nil, {}, {}
UnitExists = function(unit)
	if unit == "softenemy" then return soft ~= nil end
	if unit == "target" then return target ~= nil end
	return units[unit] ~= nil
end
UnitIsDead = function(unit) return dead[unit] or false end
UnitIsUnit = function(a, b) return a == b end
UnitCanAttack = function() return true end
C_NamePlate.GetNamePlates = function() return plates end
C_NamePlate.GetNamePlateForUnit = function(unit)
	if unit == "softenemy" then unit = soft elseif unit == "target" then unit = target end
	return unit and units[unit] or nil
end
-- luacheck: pop
ns.Reachable = function() return true end

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
-- (Timers due by then run in their order, as the game's.)
local function Pass(seconds)
	local stop = now + seconds
	while true do
		local first
		for i, t in ipairs(timers) do if t.at <= stop and (not first or t.at < timers[first].at) then first = i end end
		if not first then break end
		local t = table.remove(timers, first)
		now = math.max(now, t.at)
		t.fn()
	end
	now = stop
end
local function Soft(unit) soft = unit wow.Fire("PLAYER_SOFT_ENEMY_CHANGED") end
local function Target(unit) target = unit wow.Fire("PLAYER_TARGET_CHANGED") end
local function Add(i)
	local unit = "nameplate" .. i
	local plate = CreateFrame("Frame")
	plate.namePlateUnitToken = unit
	plate.UnitFrame = CreateFrame("Frame", nil, plate)
	plate.UnitFrame.unit = unit
	units[unit], plates[#plates + 1] = plate, plate
	wow.Fire("NAME_PLATE_UNIT_ADDED", unit)
end
local function Marked()
	local list = {}
	for i = 1, 3 do
		local arrow = units["nameplate" .. i] and ns.PlateMarkFrame(units["nameplate" .. i])
		if arrow and arrow:IsShown() then list[#list + 1] = i .. "=" .. tostring(arrow.styled) end
	end
	return table.concat(list, " ")
end
local function Is(want, text) local got = Marked() Check(got == want, text .. (got == want and "" or (": got '" .. got .. "'"))) end

local db, D, mark = ns.db, ns.DEFAULTS, ns.softMark
db.enabled, db.styleGeneral, db.handlePlateStyle, db.plateMarks, db.handlePlates = true, true, true, true, true
ns.plateMarkCheck.levels.TargetArrow = 1
for i = 1, 3 do Add(i) end

-- Off by default.
Check(D.softtargetMarkShow == false and not D.markOrder:find("softtarget", 1, true), "off by default, and not in the order")
Check(D.softtargetMarkStyle == "chevron" and D.softtargetMarkColor == "gold" and D.softtargetColorBar == false,
	"a gold chevron, the bar's own color")
ns.RefreshTargetArrows()
Soft("nameplate1")
Is("", "off: no mark")
Check(not mark.on and mark.plate == nil, "off: not listening")

-- Turned on as the page does it (Show: in the order under Target).
db.markOrder = "tapped,targetOutOfRange,target,softtarget,mouseover,focus,aggroother,aggro"
db.softtargetMarkShow = true
ns.RefreshTargetArrows()
Check(mark.on == true, "on: listening")
Is("1=softtarget", "turned on with a soft target there: marked at once")

-- The linger.
Soft(nil)
Is("1=softtarget", "lost: still marked")
Pass(1.4)
Is("1=softtarget", "1.4 s after: still marked")
Pass(0.2)
Is("", "1.6 s after: gone")
Soft("nameplate1") Soft(nil) Pass(1) Soft("nameplate1") Soft(nil)
Pass(1)
Is("1=softtarget", "back in between: the 1.5 s start again")
Pass(0.6)
Is("", "then gone 1.5 s after the last loss")
Soft("nameplate1") Soft(nil) Pass(0.5) Soft("nameplate1") Pass(5)
Is("1=softtarget", "back and kept: an old timer takes nothing away")
local before = #timers
for _ = 1, 30 do Soft(nil) Soft("nameplate1") end
Check(#timers - before <= 1, ("30 flickers: one timer (%d)"):format(#timers - before))

-- A new one at once; only the plates it left and reached.
local stamp = ns.plateMarkCheck.stamp
local s1, s2, s3 = stamp[plates[1]] or 0, stamp[plates[2]] or 0, stamp[plates[3]] or 0
Soft(nil) Soft("nameplate2")
Is("2=softtarget", "another enemy: the mark moves at once")
Check(stamp[plates[1]] == s1 + 1 and stamp[plates[2]] == s2 + 1 and (stamp[plates[3]] or 0) == s3, "only the two plates drawn again")
Soft("nameplate2")
Check(stamp[plates[2]] == s2 + 1, "the same one again: nothing drawn")

-- Your target.
Target("nameplate2")
Is("", "your target: no soft target mark on it")
db.targetArrowShow = true
ns.RefreshTargetArrows()
Is("2=target", "the Target row on: its mark")
Target(nil)
Is("2=softtarget", "target cleared: the soft target's again")

-- Let go at once.
dead.nameplate2 = true
Soft(nil)
Is("", "dead: no linger")
Soft("nameplate3")
local gone = units.nameplate3
soft = "away" -- (a soft target with no plate)
wow.Fire("PLAYER_SOFT_ENEMY_CHANGED")
Is("", "another enemy with no plate: the old one let go")
Soft("nameplate3")
wow.Fire("NAME_PLATE_UNIT_REMOVED", "nameplate3")
Check(mark.plate == nil and not ns.PlateMarkFrame(gone):IsShown(), "its plate gone: forgotten")
soft = "nameplate3"
wow.Fire("NAME_PLATE_UNIT_ADDED", "nameplate3")
Is("3=softtarget", "its plate back: marked again")

-- First one wins too, and off again.
db.plateSmartCombine = false
ns.RefreshTargetArrows()
Is("3=softtarget", "First one wins: the same mark")
Soft(nil)
db.softtargetMarkShow = false
ns.RefreshTargetArrows()
Is("", "turned off while lingering: gone")
Check(mark.on == false and mark.plate == nil, "off again: not listening")
Pass(3)
Soft("nameplate1")
Is("", "off: nothing comes back")

print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
