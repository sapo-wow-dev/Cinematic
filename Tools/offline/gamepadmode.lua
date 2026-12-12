-- Forever's gamepad UI for the offline tests: the game's temporary settings,
-- the settings it protects in fights, and fights. The stand-in (wow.lua) is
-- keyboard and mouse, never in a fight, nothing protected, so a bug that
-- needed the gamepad UI couldn't show there (Tools/gamepad-kit.md).
--   local pad = dofile("Tools/offline/gamepadmode.lua")
--   local clock = dofile("Tools/offline/restclock.lua")
--   local ns, wow = dofile("Tools/offline/load.lua")("forever", "Cinematic.toc", function(wow)
--     clock.Install() ; pad.Install(wow)
--   end)
--   pad.Pad(true)      the gamepad UI on (false: off), as the game does it
--   pad.Fight(true)    a fight starts (false: ends), with its events
--   pad.Target(true)   an enemy targeted (soft interact goes to 0 in a fight)
--   pad.stored[cvar]   what the game would save; pad.temp[cvar] what lies over it
--   pad.Reset()        then pad.blocked (a list of { cvar, stack }), pad.writes
-- What it stands for: Blizzard_Gamepad/Core.lua SetupCVarsForInputMode and
-- Blizzard_GamepadTargeting/TargetLogic.lua (engine rule
-- forever.gamepad.softtarget-temp): GetCVar reads the temporary value, SetCVar
-- stores under it, RemoveTempCVar shows the stored one again. An addon may set
-- one itself (run q223d). Blocked: rule forever.cvar.secure-flag.
local M = { stored = {}, temp = {}, blocked = {}, writes = {}, temps = 0, on = false, fight = false, target = false }

-- The settings the gamepad UI lays its own value over, and that value.
-- (Tools/padcheck.py reads this list too, and checks it against the game's
-- own code where that's exported: keep one to a line.)
M.TEMPS = {
	SoftTargetEnemy = "1",
	SoftTargetFriend = "0",
	SoftTargetIconEnemy = "0",
	SoftTargetIconFriend = "0",
	SoftTargetWithLocked = "1",
	SoftTargetMatchLocked = "1",
	SoftTargetIconInteract = "1",
	SoftTargetNameplateEnemy = "0",
	SoftTargetNameplateInteract = "0",
	SoftTargetTooltipEnemy = "0",
	SoftTargetTooltipFriend = "0",
	SoftTargetInteract = "1",
	SoftTargetInteractRange = "20",
	SoftTargetIconGameObject = "1",
	SoftTargetEnemyArc = "1",
	SoftTargetFriendArc = "2",
	SoftTargetInteractArc = "1",
	SoftTargetForce = "0",
	SoftTargetNameplateSize = "20",
	TargetAutoEnemy = "1",
	TargetAutoFriend = "1",
	TargetEnemyAttacker = "1",
	TargetAutoLock = "1",
	CameraFollowYawSpeed = "1.0",
	CameraFollowPitchSpeed = "0.5",
	CameraFollowPitchStrength = "1.0",
	CameraFollowPitchDeadZone = "0.0",
	CameraReduceUnexpectedMovement = "0",
	CameraKeepCharacterCentered = "1",
}

-- What a fight protects, and each setting's default, from the game's own list.
M.SECURE, M.DEFAULTS = {}, {}
local LIST = "Tools/engine/api/forever-cvars.txt" -- (kept on this PC, not in git)
local list = assert(io.open(LIST), LIST .. " isn't here: make it with Tools/engine/cvars.py")
for line in list:lines() do
	local name, _, default, flags = line:match("^cvar\t([^\t]+)\t([^\t]*)\t([^\t]*)\t([^\t]*)")
	if name then
		M.DEFAULTS[name] = default
		if flags:find("secure", 1, true) then M.SECURE[name] = true end
	end
end
list:close()
assert(M.SECURE.SoftTargetInteract and not M.SECURE.SoftTargetIconGameObject, "forever-cvars.txt reads differently")

local names = {} -- (the game takes a setting's name in any case)
for name in pairs(M.DEFAULTS) do names[name:lower()] = name end
local function Real(name) return names[tostring(name):lower()] or name end

local wow
local function Tell(name) if wow then wow.Fire("CVAR_UPDATE", name, M.Get(name)) end end
function M.Get(name)
	name = Real(name)
	if M.temp[name] ~= nil then return M.temp[name] end
	return M.stored[name]
end
local function Blocked(name)
	if not (M.fight and M.SECURE[name]) then return false end
	M.blocked[#M.blocked + 1] = { cvar = name, stack = debug.traceback("", 3) }
	return true
end
local function Set(name, value)
	name = Real(name)
	if M.stored[name] == nil then return end
	M.writes[name] = (M.writes[name] or 0) + 1
	if Blocked(name) then return end
	local was = M.Get(name)
	M.stored[name] = tostring(value)
	if was ~= M.stored[name] then Tell(name) end
end
local function SetTemp(name, value)
	name = Real(name)
	M.temps = M.temps + 1
	if Blocked(name) then return end
	M.temp[name] = tostring(value)
	Tell(name)
end
local function RemoveTemp(name)
	name = Real(name)
	M.temps = M.temps + 1
	if Blocked(name) then return end
	M.temp[name] = nil
	Tell(name)
end

-- (In load.lua's onInstall, after a clock's own Install.)
function M.Install(w)
	wow = w
	for name, default in pairs(M.DEFAULTS) do M.stored[name] = default end
	-- luacheck: push ignore 111 112 113 121 122
	C_CVar = { GetCVar = M.Get, SetCVar = Set, SetTempCVar = SetTemp, RemoveTempCVar = RemoveTemp,
		GetCVarDefault = function(name) return M.DEFAULTS[Real(name)] end,
		GetCVarBool = function(name) return M.Get(name) == "1" end,
		GetCVarInfo = function(name)
			name = Real(name)
			return M.Get(name), M.DEFAULTS[name], true, false, false, M.SECURE[name] or false, false
		end }
	GetCVar = M.Get
	GetCVarDefault = C_CVar.GetCVarDefault
	GetCVarBool = C_CVar.GetCVarBool
	SetCVar = function(...) return C_CVar.SetCVar(...) end
	InCombatLockdown = function() return M.fight end
	Enum = Enum or {}
	Enum.InputDeviceInterfaceType = { Mkb = 0, Gamepad = 1 }
	C_InputInterfaceStyle = { GetCurrentStyle = function() return M.on and 1 or 0 end }
	InputUtil = { IsGamepadUIEnabled = function() return M.on end }
	GamepadMainActionBarFrame = CreateFrame("Frame", "GamepadMainActionBarFrame", UIParent)
	GamepadMainActionBarFrame:Hide()
	-- luacheck: pop
end

-- (The game's own writes: never blocked, a fight or not.)
local function SoftInteract()
	if not M.on then return end
	M.temp.SoftTargetInteract = M.fight and M.target and "0" or "1"
	Tell("SoftTargetInteract")
end
function M.Pad(on)
	if on == M.on then return end
	M.on = on
	for name, value in pairs(M.TEMPS) do
		M.temp[name] = on and value or nil
		Tell(name)
	end
	SoftInteract()
	_G.GamepadMainActionBarFrame:SetShown(on)
end
function M.Fight(on)
	if on == M.fight then return end
	-- (The game tells a fight's start before it protects anything, its end after.)
	if on then wow.Fire("PLAYER_REGEN_DISABLED") end
	M.fight = on
	SoftInteract()
	if not on then wow.Fire("PLAYER_REGEN_ENABLED") end
end
function M.Target(on)
	M.target = on
	SoftInteract()
end
function M.Reset()
	M.blocked, M.writes, M.temps = {}, {}, 0
end
-- Writes since Reset: to one setting, or all of them.
function M.Writes(name)
	if name then return M.writes[name] or 0 end
	local all = 0
	for _, n in pairs(M.writes) do all = all + n end
	return all
end
return M
