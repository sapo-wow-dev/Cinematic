-- The damaged gear figure's two settings (durabilityShow, durabilityHideInCam)
-- on Menus & Info's Show Advanced page (Info bars, its switch handleInfoBars)
-- since 2026-12-10, not Quest tracker's (handleQuests): a player looked for
-- them there. Offline, Lua 5.1 via run.py, the real frames pass on pretend
-- time, frames faded as in CineMode by ns.fadeDemo:
--   python -I Tools/offline/run.py Tools/offline/durabilitypage.lua [forever|retail] < /dev/null
-- PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122
local client = arg and arg[1] or "forever"
local now = 100
local damaged = false
local ns, wow = dofile("Tools/offline/load.lua")(client, "CinematicDev.toc", function()
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
	UnitIsDeadOrGhost = function() return false end
	IsModifierKeyDown = function() return false end
	GetMouseFoci = function() return {} end
	ChatEdit_GetActiveWindow = function() return nil end
	UnitExists = function() return false end
	GetInventoryAlertStatus = function(slot) return (damaged and slot == 1) and 1 or 0 end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
end)
Minimap.GetZoom = function() return 0 end
Minimap.SetZoom = function() end
Minimap.GetZoomLevels = function() return 3 end
-- luacheck: pop
local failed = 0
local function Check(ok, text)
	print((ok and "PASS " or "FAIL ") .. text)
	if not ok then failed = failed + 1 end
end
ns.IsChatActive = function() return false end
ns.ChatCamImmersive = function() return false end
ns.CursorPosition = function() return 100, 100 end
ns.AnyUnitPartHidden = function() return false end
ns.EditModeActive = function() return false end
ns.OnTaxi = function() return false end

local db = ns.db
for _, key in ipairs(ns.HANDLE_SWITCHES or {}) do db[key] = true end

-- 1: the page the checkboxes are on (the settings built at login: load.lua).
-- (Made on first open, lazyPages: its canvas's OnShow makes it.)
local canvas
for _, f in ipairs(wow.frames) do
	if f.pageName == "Info bars" then canvas = f end
end
Check(canvas ~= nil, "the Info bars page's canvas")
if canvas and canvas._scripts.OnShow then
	local ok, err = pcall(canvas._scripts.OnShow, canvas)
	Check(ok, "the page made: " .. tostring(err or "ok"))
end
local controls = ns.infoBarsControls or {}
Check(#controls == 8, "Info bars page lists 8 controls (XP and rep 6, damaged gear 2): " .. #controls)
local damagedCheck, camCheck = controls[7], controls[8]
local function Label(c)
	local text = c and (c.Text or c.text or c.label)
	return text and text.GetText and text:GetText() or nil
end
Check(Label(damagedCheck) == ns.L["Damaged gear"], "7th: Damaged gear (" .. tostring(Label(damagedCheck)) .. ")")
Check(Label(camCheck) == ns.L["Hide in camera modes"], "8th: Hide in camera modes (" .. tostring(Label(camCheck)) .. ")")

-- 2: the switch that gates it, through the real pass.
local ticker
for _, frame in ipairs(wow.frames) do
	if frame._events and frame._events.PLAYER_STARTED_MOVING and frame._events.PLAYER_LEVEL_UP
		and frame._events.NAME_PLATE_UNIT_ADDED then
		ticker = frame
	end
end
if ticker and not ticker._scripts.OnUpdate then wow.Fire("PLAYER_ENTERING_WORLD", true, false) end
local Tick = ticker and ticker._scripts.OnUpdate
Check(Tick ~= nil, "Core.lua's tick found")
if not Tick then return print(failed .. " FAILED") end
-- (The stand-in game doesn't fade DurabilityFrame, so the gate is read where
-- it is: Frames.lua's pass asks ns.HasDurabilityAlert only once the page's
-- switch and Damaged gear let it, "and" stops before it otherwise.)
local asked = 0
local has = ns.HasDurabilityAlert
Check(has ~= nil, "ns.HasDurabilityAlert")
ns.HasDurabilityAlert = function(...)
	asked = asked + 1
	return has(...)
end
local passes = 0
local update = ns.UpdateFrames
ns.UpdateFrames = function(...)
	passes = passes + 1
	return update(...)
end
local function Run(seconds)
	for _ = 1, math.floor(seconds * 30 + 0.5) do
		now = now + 1 / 30
		pcall(Tick, ticker, 1 / 30)
	end
end
-- Whether a pass asked: a setting changed wakes one at once (passwake.lua).
local function Asked()
	if ns.BumpSettings then ns.BumpSettings() end
	asked, passes = 0, 0
	Run(2)
	return asked > 0, passes
end
ns.fadeDemo = true
damaged = true
local function Case(info, quests, show, want, text)
	db.handleInfoBars, db.handleQuests, db.durabilityShow = info, quests, show
	local got, n = Asked()
	Check(n > 0 and got == want, ("%s: %s (passes %d)"):format(text, got and "kept up if damaged" or "not kept up", n))
end
Case(true, true, true, true, "Info bars on, Damaged gear on")
Case(true, true, false, false, "Damaged gear off")
Case(false, true, true, false, "Info bars page off")
Case(true, false, true, true, "Quest tracker page off: no longer its gate")
db.handleQuests = true
ns.HasDurabilityAlert = has
damaged = false
wow.Fire("UPDATE_INVENTORY_DURABILITY")
Check(not has(), "gear fine: no alert")
damaged = true
wow.Fire("UPDATE_INVENTORY_DURABILITY")
Check(has(), "gear damaged: alert")

ns.fadeDemo = nil
print(failed == 0 and "ALL PASS" or (failed .. " FAILED"))
