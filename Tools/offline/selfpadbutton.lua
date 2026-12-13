-- Keep the shoulder when selecting yourself, from Forever's gamepad UI
-- (offline, Lua 5.1 via Tools/offline/run.py):
--   python -I Tools/offline/run.py Tools/offline/selfpadbutton.lua <forever|retail> < /dev/null
-- Friendly targeting's bottom face button (unit "player") reads "none" (the
-- game's own clear target) while the option's on, the gamepad UI's on and
-- you're out of a fight, and "player" again otherwise; a swap of the bar's
-- sides (every button reset, OnClick set again) is followed; its press down
-- counts as selecting yourself once, the Back button puts the stand-in away.
-- And the stand-in's name: your surname with it, as on the game's frames.
-- Says PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212
local client = ... or "forever"
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc")
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. client .. ": " .. name .. (detail ~= nil and (" (" .. tostring(detail) .. ")") or ""))
end
local caught = {}
local report = ns.ReportError
ns.ReportError = function(err, ...)
	caught[#caught + 1] = tostring(err)
	if report then return report(err, ...) end
end
local fight, style = false, 1
InCombatLockdown = function() return fight end
GetCVar = function(name) if name == "autoSelfCast" then return "1" end end
UnitExists = function(unit) return unit == "player" end
UnitIsUnit = function(a, b) return a == b end
Enum.InputDeviceInterfaceType = { Mkb = 0, Gamepad = 1 }
C_InputInterfaceStyle = { GetCurrentStyle = function() return style end }
C_CVar.SetTempCVar = C_CVar.SetTempCVar or function() end
ns.ShoulderCamUnlocked = function() return true end
local setting = ns.Setting
ns.Setting = function(key, ...) if key == "shoulderCam" then return true end return setting(key, ...) end

local writes = 0
local function PadButton(unit)
	local b = CreateFrame("Button", nil, UIParent)
	local attrs, post = { type = "target", unit = unit }, {}
	b.SetAttribute = function(_, key, value)
		assert(not fight, "an attribute set in a fight")
		writes = writes + 1
		attrs[key] = value
	end
	b.GetAttribute = function(_, key) return attrs[key] end
	b.HookScript = function(_, script, fn)
		assert(script == "PostClick", "hooked on " .. script)
		post[#post + 1] = fn
	end
	b.Press = function()
		for _, down in ipairs({ true, false }) do for _, fn in ipairs(post) do fn(b, "LeftButton", down) end end
	end
	return b, attrs, post
end
local me, mine, minePost = PadButton("player")
local other, others = PadButton("party3")
local back, _, backPost = PadButton(nil)
local bar = { faceBottomButton = me }
GamepadMainActionBarFramePageUnitFriendlyTargetingActionBar = bar
GamepadMainActionBarFrame = CreateFrame("Frame", "GamepadMainActionBarFrame", UIParent)
GamepadMainActionBarFrame.PageUnit = { actionBars = { topBar = { Right = { ActionButton3 = back } } } }
-- (Your target frame's spot, in numbers: the stand-ins' answers aren't.)
TargetFrame = CreateFrame("Frame", "TargetFrame", UIParent)
TargetFrame.GetLeft, TargetFrame.GetTop = function() return 600 end, function() return 700 end
TargetFrame.GetEffectiveScale = function() return 0.8 end
TargetFrame.TargetFrameContainer = false
-- luacheck: pop

local db = ns.db
db.shoulderCam, db.shoulderCamFakeSelf = true, false
local function Tick() wow.Fire("PLAYER_REGEN_ENABLED") end
Tick()
Check("off: the game's own", mine.unit == "player" and writes == 0, mine.unit)

db.shoulderCamFakeSelf = true
Tick()
if client == "retail" then
	Check("retail: no gamepad UI, left alone", mine.unit == "player" and writes == 0, mine.unit)
else
	Check("on: clears your target", mine.unit == "none" and mine.type == "target", mine.unit)
	Check("on: counted, so the look runs till it's put back", ns.ShoulderFakeSelfState().anyArmed)
	Check("on: doesn't keep the quarter second look going", not ns.ShoulderFakeSelfState().partyArmed)
	local was = writes
	Tick() Tick()
	Check("on: written once", writes == was and #minePost == 1 and #backPost == 1, writes - was)

	local selects = ns.ShoulderSelfTargetSelects()
	me.Press()
	Check("a press counts once (down, not up)", ns.ShoulderSelfTargetSelects() == selects + 1)
	local up = ns.ShoulderSelfTargetUp()
	Check("a press: the target frame of you up", up)
	back.Press()
	Check("Back: the target frame of you away", up and not ns.ShoulderSelfTargetUp())

	-- The sides swapped: the game resets all and gives "player" to another.
	mine.unit, mine.type, others.unit, bar.faceBottomButton = nil, "action", "player", other
	Tick()
	Check("swapped: the new button covered", others.unit == "none", others.unit)
	Check("swapped: the old one left as the game set it", mine.unit == nil and mine.type == "action", mine.unit)
	selects = ns.ShoulderSelfTargetSelects()
	me.Press()
	Check("swapped: the old one's press doesn't count", ns.ShoulderSelfTargetSelects() == selects)

	-- The option off in a fight: held, put back after it.
	fight = true
	db.shoulderCamFakeSelf = false
	Tick()
	Check("in a fight: left as it is", others.unit == "none", others.unit)
	fight = false
	Tick()
	Check("off: the game's own again", others.unit == "player", others.unit)
	Check("off: nothing set up", not ns.ShoulderFakeSelfState().anyArmed)

	db.shoulderCamFakeSelf = true
	Tick()
	Check("on again: covered", others.unit == "none", others.unit)
	style = 0
	Tick()
	Check("the gamepad UI off: the game's own again", others.unit == "player", others.unit)
end

-- Its name, as the game's unit frames write it: the surname with it, unless
-- you've set yours not to show; the plain name where the game has neither.
-- luacheck: push ignore 111 112 113 121 122
local showSurname = true
UnitName = function() return "Sapo", "Druid" end
C_PlayerInfo = C_PlayerInfo or {}
C_PlayerInfo.ShouldDisplaySurname = function() return showSurname end
NameUtil = { GetUnitFirstName = function() return (UnitName("player")) end }
GetUnitName = function() return "Sapo Druid" end
RegionalUniqueNamesEnabled = function() return true end
local function NameNow()
	ns.ShoulderSelfTargetBeside(0)
	local frame = ns.ShoulderSelfTargetFrame()
	local text
	frame.name.SetText = function(_, value) text = value end
	ns.ShoulderSelfTargetBeside(0)
	ns.ShoulderSelfTargetBeside(nil)
	return text
end
local name = NameNow()
Check("name: with the surname", name == "Sapo Druid", name)
showSurname = false
name = NameNow()
Check("name: the surname set not to show", name == "Sapo", name)
RegionalUniqueNamesEnabled, GetUnitName = nil, nil
name = NameNow()
Check("name: a client with neither", name == "Sapo", name)
-- luacheck: pop

Check("no errors", #caught == 0, caught[1])
print(fails == 0 and "ALL PASS" or (fails .. " FAILED"))
if fails > 0 then os.exit(1) end
