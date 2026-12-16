-- The dev copy's catch for the game's buff frame tainted (PadCloseTest.lua
-- ns.BuffTaintScan / ns.BuffTaintCatch, fed by ErrorWindow.lua ns.DevTap),
-- offline (Lua 5.1 via run.py):
--   python -I Tools/offline/run.py Tools/offline/bufftaintcatch.lua
-- With q6737's own errors (BuffFrame.lua:1338 then 1234 x hundreds, then
-- SetPreferredGamepadInteractTarget forbidden): the first buff error logs
-- one scan under "bufftaint" with every slot an addon wrote and who (a
-- button's buttonInfo, the footer, a global), the rest of the burst logs
-- nothing; an error that isn't the buff frame's doesn't take the one catch.
-- PASS or FAIL lines.
-- luacheck: push ignore 111 112 113 121 122 143
package.path = "Tools/offline/?.lua;" .. package.path
local wow = dofile("Tools/offline/wow.lua")
wow.Install("forever")

-- Taint, as issecurevariable reads it: { [table] = { key = "AddonName" } }.
local tainted = {}
local function Taint(t, key, who) tainted[t] = tainted[t] or {}; tainted[t][key] = who end
issecurevariable = function(t, key)
	if type(t) == "string" then t, key = _G, t end
	local who = tainted[t] and tainted[t][key]
	if who then return false, who end
	return true
end
issecretvalue = function() return false end
InCombatLockdown = function() return false end
UnitAffectingCombat = function() return false end
GetNumGroupMembers = function() return 6 end
GetRealZoneText = function() return "Warsong Gulch" end
InputUtil = { IsGamepadUIEnabled = function() return true end }

-- The game's pieces the scan walks: the buff frame with two buttons and its
-- gamepad footer, the CVar copy, the controller.
local button1, button2 = wow.CreateFrame("Button"), wow.CreateFrame("Button")
button1.buttonInfo = { expirationTime = 100, auraType = "Buff" }
BuffFrame = wow.CreateFrame("Frame", "BuffFrame")
BuffFrame.auraFrames = { button1, button2 }
BuffFrame.footer = { promptedBindingsActive = {} }
BuffFrame.auraTooltipQueue = {}
DebuffFrame = wow.CreateFrame("Frame", "DebuffFrame")
DebuffFrame.auraFrames = {}
PlayerFrame = wow.CreateFrame("Frame", "PlayerFrame")
PlayerFrame.unit = "player"
CVarCallbackRegistry = { cvarValueCache = { buffDurations = "1" } }
SmartNavigation = { activeInfo = nil }
GamepadMode = { FrameControlsManager = { isUIFocused = false, shownFrames = {} } }
-- luacheck: pop
-- luacheck: globals BuffFrame GamepadMode

local lines = {}
local ns = {
	Log = function(category, text) lines[#lines + 1] = { category, text } end,
	Flag = function(v) return v end,
	IsCineModeOn = function() return true end,
	IsSuspended = function() return false end,
	TestKit = { Define = function() end },
}
assert(loadfile("Dev/PadCloseTest.lua"))("CinematicDev", ns)

local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
local function Logged(find)
	local n = 0
	for _, line in ipairs(lines) do
		if line[1] == "bufftaint" and (not find or line[2]:find(find, 1, true)) then n = n + 1 end
	end
	return n
end

Check(type(ns.BuffTaintScan) == "function" and type(ns.BuffTaintCatch) == "function", "the file loaded")
local clean = ns.BuffTaintScan()
Check(clean ~= nil and next(clean) == nil, "clean: no slot written by an addon")

-- Not the buff frame's: a drunk-cam listener error doesn't take the catch.
ns.BuffTaintCatch("error", "Interface/AddOns/CinematicDev/Dev/DrunkCamTest.lua:253: attempt to compare local 'msg'")
Check(Logged() == 0 and not ns.BuffTaintCaught(), "another error: no scan, the catch kept")

-- q6737: slots written, then the burst.
Taint(button1, "buttonInfo", "CinematicDev")
Taint(BuffFrame.footer, "promptedBindingsActive", "CinematicDev")
Taint(GamepadMode.FrameControlsManager, "isUIFocused", "CinematicDev")
Taint(_G, "BUFF_WARNING_TIME", "OtherAddon")
local err = "Interface/AddOns/Blizzard_BuffFrame/BuffFrame.lua:1338: attempt to compare field 'expirationTime'"
	.. " (a secret number value, while execution tainted by 'CinematicDev')"
ns.BuffTaintCatch("error", err)
for _ = 1, 300 do
	ns.BuffTaintCatch("error", "Interface/AddOns/Blizzard_BuffFrame/BuffFrame.lua:1234: attempt to perform arithmetic")
end
ns.BuffTaintCatch("forbidden", "CinematicDev: SetPreferredGamepadInteractTarget()")
Check(Logged("first this session") == 1, "one scan for the whole burst")
Check(Logged("BuffFrame.lua:1338") == 1 and Logged("group 6") == 1 and Logged("Warsong Gulch") == 1,
	"the scan's line has the error and the state")
Check(Logged("4 slot(s) written by an addon, 3 by Cinematic") == 1, "every slot counted, ours apart")
Check(Logged("BuffFrame.auraFrames[1].buttonInfo (by CinematicDev)") == 1, "a button's buttonInfo named with who")
Check(Logged("BuffFrame.footer.promptedBindingsActive (by CinematicDev)") == 1, "the footer's slot named")
Check(Logged("FrameControlsManager.isUIFocused (by CinematicDev)") == 1, "the controller's slot named")
Check(Logged("_G.BUFF_WARNING_TIME (by OtherAddon)") == 1, "a global the buff code reads named")
Check(ns.BuffTaintCaught(), "caught this session")

-- A forbidden alone (a session where it comes first, qb2ea) takes the catch too.
assert(loadfile("Dev/PadCloseTest.lua"))("CinematicDev", ns)
lines = {}
ns.BuffTaintCatch("forbidden", "CinematicDev: SetPreferredGamepadInteractTarget()")
Check(Logged("first this session: forbidden") == 1, "a SetPreferredGamepadInteractTarget forbidden first: scanned")

print(failed == 0 and "PASS bufftaintcatch: all" or ("FAIL bufftaintcatch: %d failed"):format(failed))
os.exit(failed == 0 and 0 or 1)
