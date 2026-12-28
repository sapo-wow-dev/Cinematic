-- A gamepad button held: the bars stay up till it's let go, and the frames'
-- pass isn't run for it every tick (fix card
-- Tools/audits/2026-12-28-gamepad-held-pass.md; the audit kit's matrix):
--   python -I Tools/offline/run.py Tools/offline/gamepadheldmatrix.lua [forever|retail] < /dev/null
-- The watch and the pass on a small tick of Core.lua's kind: a pass when one
-- is asked for at once (ns.framesWake) or at a time (ns.WakeFramesAt), else
-- every 5 s. Each cell: the bars' reveal while held (after its first second),
-- the passes in 6 s of holding (few: under 3 a second; many), and whether it's
-- over 4 s after letting go. button: a trigger, the left stick, or none.
-- press: Reveal on press on or off. hold: Stay after a press.
-- luacheck: push ignore 111 112 113 121 122 142 143 212
local client = arg and arg[1] or "forever"
local now, down, name = 1000, false, "PADLTRIGGER"
local sections = {}
local wakeAt
local ns = dofile("Tools/offline/load.lua")(client, "Cinematic.toc", function(_, space)
	setmetatable(space, { __newindex = function(t, key, value)
		if key == "Profiled" then
			local made = value
			value = function(section, fn, ...)
				local run = made(section, fn, ...)
				sections[section] = run
				return run
			end
		end
		rawset(t, key, value)
	end })
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
	UnitIsDeadOrGhost = function() return false end
	IsFalling = function() return false end
	GetCursorPosition = function() return 900, 100 end
	GetMouseFoci = function() return { WorldFrame } end
	GetMouseFocus = function() return WorldFrame end
	GetBindingAction = function() return "" end
	ChatEdit_GetActiveWindow = function() return nil end
	LootFrame = { IsShown = function() return false end }
	C_GamePad = { GetActiveDeviceID = function() return 1 end,
		GetDeviceMappedState = function() return { buttons = { down } , sticks = {} } end }
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
end)
local db = ns.db
db.handleFrames, db.handleGamepad, db.handleGamepadBars = true, true, true
ns.PageOn = function() return true end
ns.IsGamePadOn = function() return true end
ns.IsFishingNow = function() return false end
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end
ns.SpellbookOpen = function() return false end
ns.MarkChatHolders = function() end
ns.PadButtonName = function() return name end
ns.WakeTick = function() end
ns.WakeFramesAt = function(t) if t and t > now and (not wakeAt or t < wakeAt) then wakeAt = t end end
for _, list in ipairs({ "cineShow", "combatShow", "quietShow", "camShow", "enemyShow", "friendlyShow",
	"bgShow", "worldShow", "cityShow", "groupShow", "instanceShow" }) do
	db[list] = db[list] or {}
	db[list].gamepadbars = false
end
local frame = CreateFrame("Frame", nil, UIParent)
frame.IsVisible = function() return true end
frame.IsMouseOver = function() return false end
frame.GetRect = function() return 50, 50, 10, 10 end
wipe(ns.managed)
local entry = { frame = frame, name = "GamepadMainActionBarFrame", group = "gamepadbars", alpha = 1 }
ns.managed[1] = entry
ns.KEEP_UP.GamepadMainActionBarFrame = nil
local watch = assert(sections["Gamepad watch"], "no Gamepad watch section")

local passes, last = 0, now
local function Run(seconds)
	local low = 1
	for _ = 1, seconds * 30 do
		now = now + 1 / 30
		watch(frame, 1 / 30)
		if wakeAt and now >= wakeAt then ns.framesWake = ns.framesWake or "end" end
		if ns.framesWake or now - last >= 5 or ns.framesSettled == false then
			passes = ns.framesWake and passes + 1 or passes
			ns.framesWake, wakeAt = nil, nil
			ns.UpdateFrames(true, now - last)
			last = now
		end
		low = math.min(low, entry.alpha or 1)
	end
	return low
end

local Matrix = dofile("Tools/offline/matrix.lua")
Matrix.Run({
	name = "gamepad-held",
	fixed = { client = client },
	dims = {
		{ "button", { "trigger", "stick", "none" } },
		{ "press", { "on", "off" } },
		{ "hold", { "short", "long" } },
	},
	cell = function(c)
		down, name = false, c.button == "stick" and "PADLSTICKUP" or "PADLTRIGGER"
		db.gamepadPressReveal = c.press == "on"
		db.gamepadPressHold = c.hold == "short" and 1 or 3
		if ns.BumpSettings then ns.BumpSettings() end
		Run(12)
		local before = (entry.alpha or 1) > 0.5 and "up" or "down"
		down = c.button ~= "none"
		Run(2)
		passes = 0
		local low = Run(6)
		local few = passes < 18 and "few" or "many"
		down = false
		Run(db.gamepadPressHold + 4)
		return ("before=%s held=%s passes=%s after=%s"):format(before, low > 0.99 and "up" or "down", few,
			(entry.alpha or 1) > 0.5 and "up" or "down")
	end,
	pins = {
		{ "", "before=down held=down passes=few after=down" },
		{ "button=trigger press=on", "before=down held=up passes=few after=down" },
	},
})
-- luacheck: pop
