-- Hidden nameplates take no clicks (offline, Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/plateclicks.lua
-- Every state of Tools/tests/plate-click.md's table, mid-fade ones and
-- reversals included (B93: the UI's click-through was checked hidden and shown
-- only). Plates/PlateClicks.lua alone, on a stand-in. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 142 143
local now, locked, timers, events = 100, false, {}, nil
GetTime = function() return now end
InCombatLockdown = function() return locked end
C_Timer = { After = function(wait, fn) timers[#timers + 1] = { at = now + wait, fn = fn } end }
NamePlateSetupOptions = {}
local own, byUnit = nil, {}
C_NamePlate = { GetNamePlateForUnit = function(unit) if unit == "player" then return own end return byUnit[unit] end }
CreateFrame = function()
	return { RegisterEvent = function() end, SetScript = function(_, _, fn) events = fn end }
end
hooksecurefunc = function(object, key, fn)
	local real = object[key]
	object[key] = function(...) real(...) fn(...) end
end
local sight, hover, held = {}, false, {}
local ns = {
	Reachable = function() return true end,
	PlateSightOf = function(plate) return sight[plate] or 1 end,
	plates = { HoverWanted = function() return hover end, HoverNameWanted = function() return false end },
	HealVisionPlateUnit = function(unit) return held[unit] end,
}
assert(loadfile("Plates/PlateClicks.lua"))("Cinematic", ns)
-- luacheck: pop
local Clicks = ns.PlateClicks

local failed, count = 0, 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end

local function Plate()
	count = count + 1
	local plate = { clicks = true, calls = 0, namePlateUnitToken = "nameplate" .. count }
	function plate:CanChangeHitTestPoints() return true end
	function plate:ClearAllHitTestPoints() self.clicks, self.calls = false, self.calls + 1 end
	plate.UnitFrame = { UpdateHitTestArea = function() plate.clicks, plate.calls = true, plate.calls + 1 end,
		GetNamePlateFrame = function() return plate end }
	byUnit[plate.namePlateUnitToken] = plate
	return plate
end
-- Time passes, the due timers run.
local function Wait(seconds)
	now = now + seconds
	for i = #timers, 1, -1 do
		local timer = timers[i]
		if timer.at <= now then table.remove(timers, i) timer.fn() end
	end
end
-- One frame of a fade: the whole plate's alpha (body and name with it).
local function Step(plate, alpha, body, name, mark)
	Wait(0.02)
	Clicks.Update(plate, alpha, body or 1, name or 0, mark or 0)
end

local plate = Plate()
Step(plate, 0)
Check(not plate.clicks, "hidden: clicks go through")
Step(plate, 0.05)
Check(plate.clicks, "fading in, first step: clicks at once")
Step(plate, 0.6)
Check(plate.clicks, "fading in, half way: clicks")
Step(plate, 0.4)
Check(not plate.clicks, "turned round to fading out: through")
Step(plate, 0.5)
Check(plate.clicks, "turned round again to fading in: clicks")
Step(plate, 1)
Clicks.Full(plate)
Check(plate.clicks, "whole: clicks")
Step(plate, 0.7)
Check(not plate.clicks, "fading out from whole: through")
Step(plate, 0)
Wait(1)
Check(not plate.clicks, "hidden and at rest: still through after the settle")

plate = Plate()
Step(plate, 0.3)
Check(plate.clicks, "first seen partly faded (opacity): clicks")
Step(plate, 0.2)
Check(not plate.clicks, "falling to a faint floor: through while it falls")
Wait(0.5)
Check(plate.clicks, "stood still at the faint floor: clicks again")
local calls = plate.calls
Step(plate, 0.2)
Step(plate, 0.2)
Check(plate.calls == calls, "at rest: no game calls")

plate = Plate()
Step(plate, 1, 0, 0.8)
Check(plate.clicks, "name alone shown: clicks")
sight[plate] = 0
Clicks.Sight(plate)
Wait(0.5)
Check(not plate.clicks, "name faded by distance, no body: through")
sight[plate] = nil
Clicks.Sight(plate)
Check(plate.clicks, "name back in sight: clicks")
plate = Plate()
Step(plate, 1, 0, 0, 0.9)
Check(plate.clicks, "raid mark alone shown: clicks")

hover = true
plate = Plate()
Step(plate, 0)
Check(plate.clicks, "Mouseover row on: never cleared")
hover = false
plate = Plate()
held[plate.namePlateUnitToken] = true
Step(plate, 0)
Check(plate.clicks, "Heal Vision holds it: never cleared")
own = Plate()
Step(own, 0)
Check(own.clicks, "your own plate: never cleared")
ns.addonPlateAlpha = function() end
plate = Plate()
Step(plate, 0)
Check(plate.clicks and plate.calls == 0, "another nameplate addon: never touched")
ns.addonPlateAlpha = nil

plate = Plate()
Step(plate, 0)
plate.UnitFrame:UpdateHitTestArea()
Check(not plate.clicks, "the game sets the hit area again on a hidden plate: cleared again")

events(nil, "PLAYER_REGEN_DISABLED")
Check(plate.clicks, "a fight starting: given back")
locked, calls = true, plate.calls
Step(plate, 0)
local fresh = Plate()
Step(fresh, 0)
Check(plate.clicks and fresh.clicks and plate.calls == calls and fresh.calls == 0,
	"in a fight: nothing touched, new plates included")
locked = false
events(nil, "PLAYER_REGEN_ENABLED")
Check(not plate.clicks and not fresh.clicks, "the fight over: hidden ones go through again")

-- (The game sets the hit area for every unit a plate is given.)
events(nil, "NAME_PLATE_UNIT_REMOVED", plate.namePlateUnitToken)
plate.UnitFrame:UpdateHitTestArea()
Check(plate.clicks, "the plate reused: the game's hit area stands, not cleared again")
Step(plate, 0.1)
Check(plate.clicks, "reused for a unit coming in: clicks")
plate = Plate()
Step(plate, 0)
events(nil, "NAME_PLATE_UNIT_REMOVED", plate.namePlateUnitToken)
Wait(1)
local before = Clicks.Count()
local gone = Plate()
Step(gone, 0)
events(nil, "NAME_PLATE_UNIT_REMOVED", gone.namePlateUnitToken)
Check(Clicks.Count() == before, "a removed plate is off the cleared list (run qe0fa: 2 left in a fight)")

print(failed == 0 and "ALL PASSED" or (failed .. " FAILED"))
