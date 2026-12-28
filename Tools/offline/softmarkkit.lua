-- /cine debug softmark (Dev/SoftMarkTest.lua) run offline through the kit on a
-- stand-in world: three enemies with plates, a soft target that moves between
-- them (each move fires PLAYER_SOFT_ENEMY_CHANGED), a gap with none, a hard
-- target and a fight that start when the steps ask for them. Every step runs,
-- the verdicts pass, the box ends hidden, the settings are put back; and with
-- a world whose events never fire the missed-change verdict says FAIL.
--   python -I Tools/offline/run.py Tools/offline/softmarkkit.lua < /dev/null
-- luacheck: push ignore 111 112 113 121 122 212 431
local clock = dofile("Tools/offline/restclock.lua")
local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function(w)
	clock.Install()
end)
clock.Watch(wow, {})
ns.IsCineModeOn = function() return true end -- (the test keeps CineMode on, as the user plays)

-- (The stand-in's GetPoint is fixed: frames made from here remember their points.)
local realCreate = CreateFrame
CreateFrame = function(...)
	local f = realCreate(...)
	local pts = {}
	f.SetPoint = function(_, point, rel, relPoint, x, y) pts[#pts + 1] = { point, rel, relPoint, x, y } end
	f.ClearAllPoints = function() for k in pairs(pts) do pts[k] = nil end end
	f.GetPoint = function(_, n) local p = pts[n or 1] if p then return p[1], p[2], p[3], p[4], p[5] end end
	return f
end

local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

-- The world.
local world = { soft = nil, target = nil, fight = false, announce = true }
local units = {
	a = { guid = "Creature-0-1-2-3-100-0000000A", name = "Boar", token = "nameplate1" },
	b = { guid = "Creature-0-1-2-3-101-0000000B", name = "Wolf", token = "nameplate2" },
	c = { guid = "Creature-0-1-2-3-102-0000000C", name = "Bear", token = "nameplate3" },
}
local plates = {}
for _, u in pairs(units) do
	local plate = CreateFrame("Frame")
	plate.UnitFrame = CreateFrame("Frame")
	plate.UnitFrame.unit = u.token
	plate.UnitFrame.HealthBarsContainer = {}
	plate.UnitFrame.HealthBarsContainer.healthBar = CreateFrame("StatusBar")
	plate.UnitFrame.SoftTargetFrame = { Icon = CreateFrame("Frame") }
	plate.UnitFrame.SoftTargetFrame.Icon.GetAtlas = function() return "Cursor_Attack_32" end
	plate.UnitFrame.SoftTargetFrame.Icon.GetTexture = function() return nil end
	plate.UnitFrame.SoftTargetFrame.Icon.GetEffectiveAlpha = function() return 1 end
	plate.UnitFrame.SoftTargetFrame.Icon.IsVisible = function() return true end
	plate.UnitFrame.SoftTargetFrame.Icon:Show()
	u.plate = plate
	plates[#plates + 1] = plate
end
local function Unit(unit)
	if unit == "softenemy" then return world.soft and units[world.soft] end
	if unit == "target" then return world.target and units[world.target] end
	for _, u in pairs(units) do if u.token == unit then return u end end
end
UnitExists = function(unit) return Unit(unit) ~= nil end
UnitGUID = function(unit) local u = Unit(unit) return u and u.guid or nil end
UnitName = function(unit) local u = Unit(unit) return u and u.name or nil end
UnitIsUnit = function(a, b) local x, y = Unit(a), Unit(b) return x ~= nil and x == y end
UnitHealth = function() return 100 end
UnitHealthMax = function() return 100 end
UnitCanAttack = function(_, unit) return Unit(unit) ~= nil end
UnitClassification = function() return "normal" end
UnitLevel = function() return 10 end
UnitCastingInfo = function() return nil end
UnitReaction = function() return 2 end
InCombatLockdown = function() return world.fight end
C_NamePlate = C_NamePlate or {}
C_NamePlate.GetNamePlates = function() return world.noPlates and {} or plates end
C_NamePlate.GetNamePlateForUnit = function(unit)
	if world.noPlates then return nil end
	local u = Unit(unit)
	return u and u.plate or nil
end
SetUnitCursorTexture = function() return true end
UnitIsDead = function() return false end
ns.Reachable = function() return true end
-- (The settings page can't be drawn here: a page of one switch, writing what the real one does. The real switch,
-- its order and its Undo: platepage.lua smart.)
ns.OpenOptions = function() end
ns.platePage = { under = { IsVisible = function() return true end }, Go = function() end,
	LineOn = function() return ns.db.softtargetMarkShow == true end,
	pages = { home = { lines = { softtarget = { switch = { Click = function()
		ns.db.markOrder = ns.db.markOrder:gsub(",target,", ",target,softtarget,")
		ns.db.softtargetMarkShow = true
		ns.RefreshTargetArrows()
	end } } } } } }
ns.plateMarkCheck.levels.TargetArrow = 1
local cvars = { SoftTargetEnemy = "3", SoftTargetIconEnemy = "0", SoftTargetNameplateSize = "19", nameplateShowEnemies = "1" }
local realGet = GetCVar
GetCVar = function(name) if cvars[name] ~= nil then return cvars[name] end return realGet and realGet(name) end
SetCVar = function(name, value) cvars[name] = tostring(value) end
-- (The read step starts from the game's default, 5fed90e9: the game's own answer here is 0 for the icon.)
GetCVarDefault = function(name) return name == "SoftTargetIconEnemy" and "0" or nil end

local function Move(to)
	world.soft = to
	if world.announce then wow.Fire("PLAYER_SOFT_ENEMY_CHANGED") end
end

-- Moves every 2-3 s: a, b, none, b, c, none, a ... while the run goes.
local script = { "a", "b", false, "b", "c", false, "a", "c" }
local at, i = 0, 0
local function Drive()
	local log = CinematicDB.softMarkTestLog or {}
	local text = table.concat(log, "\n")
	-- (The world gives what each step asks for.)
	if text:find("step 5") and not world.target then world.target = "a" end
	if text:find("step 6") and not world.fight then world.fight = true end
	if text:find("step 7") then world.target, world.fight = nil, false end
	if clock.now >= at then
		i = i % #script + 1
		Move(script[i] or nil)
		at = clock.now + 2.5
	end
end

local function Run(name, announce)
	world.announce = announce
	world.soft, world.target, world.fight = nil, nil, false
	CinematicDB.softMarkTestLog = nil
	at, i = 0, 0
	ns.HandleSlash("debug softmark full") -- (full: the proven steps too)
	for _ = 1, 900 do
		Drive()
		clock.Advance(0.5)
		local log = CinematicDB.softMarkTestLog or {}
		if #log > 0 and tostring(log[#log]):find("DONE") then break end
	end
	local log = CinematicDB.softMarkTestLog or {}
	local text = table.concat(log, "\n")
	return log, text
end

local log, text = Run("announced", true)
-- (One line must match: a pattern across lines passed on an earlier PASS.)
local function Has(pattern)
	for line in text:gmatch("[^\n]+") do
		if line:find(pattern) then return true end
	end
	return false
end
Check("the run reached the end", Has("DONE") or Has("summary"), #log .. " lines")
Check("the context line says the gamepad UI off", Has("gamepad UI false"))
Check("soft step: the soft target changed at least 3 times", Has("PASS.-changed at least 3 times"))
Check("soft step: no change without an event", Has("PASS.-no change the event did not announce"))
Check("soft step: a plate by token every pick", Has("PASS.-a plate found by token for every pick"))
Check("soft step: token and scan agree", Has("PASS.-the plate by token is the one UnitIsUnit finds"))
Check("icon step: the game's icon verdict passes", Has("PASS.-the game's own icon shows"))
Check("mark step: placed right every time", Has("PASS.-the box placed on the right plate for every pick"))
Check("mark step: ends on the soft plate or hidden", Has("PASS.-at the end the box is on the soft target"))
Check("locked step: counts the hard target against the soft one", Has("with a hard target held: soft was the same unit"))
Check("fight step: a soft target seen in a fight", Has("PASS.-a soft target seen in a fight"))
Check("built step: the row turned on by its switch", Has("PASS.-its switch turns it on"))
Check("built step: the chevron on the soft target's plate", Has("PASS.-the chevron is on the soft target's plate"))
Check("built step: lets go about 1.5 s after a loss", Has("PASS.-lets go about 1.5 s after a loss %([1-9]"))
Check("built step: the setting put back", not ns.db.softtargetMarkShow and not tostring(ns.db.markOrder or ""):find("softtarget", 1, true),
	tostring(ns.db.softtargetMarkShow) .. " " .. tostring(ns.db.markOrder))
Check("no FAIL line at all", not Has("FAIL"), (text:match("[^\n]*FAIL[^\n]*") or ""))
Check("the gaps are logged with their length", Has("gaps with no soft target then a pick: %d"))
Check("the hold table is logged (0 to 2.5 s)", Has("a mark held 0.6 s after the soft target goes: shows %d+%% of the") and Has("a mark held 2.5 s"))
Check("the fight step logs the target it had", Has("fields in fight units"))
Check("CineMode is not turned off by the run", not Has("CineMode came on: turned off again"))
Check("the icon setting is put back as it was", cvars.SoftTargetIconEnemy == "0", cvars.SoftTargetIconEnemy)

local _, text2 = Run("silent world", false)
text = text2
Check("a world whose events never fire: the missed-change verdict FAILs", Has("FAIL.-no change the event did not announce"))

-- q3ef3 (2026-12-17): with no plate the icon step returned early and left the
-- account's SoftTargetIconEnemy at 1. Every exit puts it back.
world.noPlates = true
local _, text3 = Run("no plates", true)
text = text3
Check("no plates: the icon step says so", Has("FAIL.-the soft target has a plate to look at"))
Check("no plates: SoftTargetIconEnemy is back to 0 after the step", cvars.SoftTargetIconEnemy == "0", cvars.SoftTargetIconEnemy)
world.noPlates = nil

if fails > 0 or os.getenv("KIT_LOG") then print(table.concat(log, "\n")) end
if fails > 0 then
	print(fails .. " check(s) failed")
	os.exit(1)
end
print("all checks passed")
-- luacheck: pop
