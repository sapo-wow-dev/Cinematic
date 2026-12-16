-- The uncovered-frames finder (Dev/Uncovered.lua) on the personal resource
-- display's power bar, Forever, the real frames pass in CineMode:
--   python -I Tools/offline/run.py Tools/offline/uncoveredprd.lua < /dev/null
-- Run qcd67 (2026-12-16) listed PersonalResourceDisplayFrame.PowerBar as
-- ignoring its faded parent's alpha: the Personal resource bar row holds it
-- (Frames.lua, personalPower: it ignores the display's alpha on purpose and
-- takes the row's). Checks: with both rows hidden the bar is held, out, and not
-- listed; with the resource row on Always it's held, up, and still not listed
-- (the row shows it); a part of the display ignoring its fade that we don't
-- hold still is. PASS or FAIL per check.
-- luacheck: push ignore 111 112 113 121 122 212 431
local fails = 0
local function Check(name, ok, detail)
	if not ok then fails = fails + 1 end
	print((ok and "PASS " or "FAIL ") .. name .. (detail and (" (" .. tostring(detail) .. ")") or ""))
end

local GAME = { UIParent = true, PersonalResourceDisplayFrame = true }
local now = 100
local display, bar, stray
local ns, wow = dofile("Tools/offline/load.lua")("forever", "CinematicDev.toc", function()
	C_AddOns.GetNumAddOns = function() return 0 end
	GetNumAddOns = C_AddOns.GetNumAddOns
	GetTime = function() return now end
	InCombatLockdown = function() return false end
	UnitAffectingCombat = function() return false end
	MouseIsOver = function() return false end
	UnitIsDeadOrGhost = function() return false end
	UnitIsDead = function() return false end
	UnitIsGhost = function() return false end
	GetMouseFoci = function() return {} end
	ChatEdit_GetActiveWindow = function() return nil end
	UnitExists = function() return false end
	C_Minimap = setmetatable({ GetNumTrackingTypes = function() return 0 end },
		{ __index = function() return function() end end })
	issecretvalue = function() return false end
	UnitHealth = function() return 1000 end
	UnitHealthMax = function() return 1000 end
	UnitPower = function() return 100 end
	UnitPowerMax = function() return 100 end
	UnitPowerType = function() return 0, "MANA" end
	local Was = GetCVar
	GetCVar = function(name, ...) if name == "nameplateShowSelf" then return "1" end return Was(name, ...) end
	GetCVarBool = function(name) return GetCVar(name) == "1" end
	display = CreateFrame("Frame", "PersonalResourceDisplayFrame", UIParent)
	for _, key in ipairs({ "UnitFrame", "healthBar", "HealthBarsContainer", "AlternatePowerBar", "ClassFrameContainer",
		"powerBar", "classPowerBar" }) do display[key] = false end
	rawset(_G, "NamePlateDriverFrame", false)
	bar = CreateFrame("StatusBar", nil, display)
	display.PowerBar = bar
	-- (A part of the display that ignores its fade and isn't a power bar: still a leak.)
	stray = CreateFrame("Frame", nil, display)
end)
local M = wow.Methods
function M:SetIgnoreParentAlpha(on) self._ignore = on and true or false end
function M:IsIgnoringParentAlpha() return self._ignore or false end
function M:GetParentKey() return nil end
function M:GetRect() return 10, 20, 100, 30 end
function M:SetAtlas(atlas) self._atlas = atlas end
function M:GetAtlas() return self._atlas end
function M:SetFrameStrata(strata) self._strata = strata end
function M:GetFrameStrata() return self._strata or "MEDIUM" end
function M:SetAlpha(alpha) self._alpha = alpha end
function M:GetAlpha() return self._alpha or 1 end
issecurevariable = function(a, b)
	if b ~= nil or GAME[a] then return true end
	return false, "SomeAddon"
end
UIPanelWindows, UISpecialFrames = {}, {}
bar.GetParent = function() return display end
stray.GetParent = function() return display end
bar:CreateTexture():SetAtlas("UI-HUD-CoolDownManager-Bar-BG")
stray:CreateTexture():SetAtlas("stray-art")
ns.MarkChatHolders = function() end
ns.IsChatActive = function() return false end
ns.EditModeActive = function() return false end
ns.ChatCamImmersive = function() return false end
Minimap.GetZoom = function() return 0 end
Minimap.SetZoom = function() end
Minimap.GetZoomLevels = function() return 3 end

local db = ns.db
for _, key in ipairs(ns.HANDLE_SWITCHES) do db[key] = true end
db.personalResources = true
db.cineShow = db.cineShow or {}
db.fadeOutTime, db.fadeInTime, db.combatFadeInTime, db.calmTime = 0.2, 0.2, 0.2, 0.2

local function Pass(seconds)
	for i = 1, seconds * 60 do
		now = now + 1 / 60
		if i % 4 == 1 then ns.UpdateFrames(true, 1 / 15) end
	end
end
local function Listed(frame)
	local result
	CinematicDB.uncoveredSeen = nil
	ns.FindUncovered(function(res) result = res end, { now = true, noSave = true })
	for _, item in ipairs(result and result.found or {}) do
		if item.frame == frame then return item end
	end
end

-- Both rows hidden (CineMode on): the display out, the bar held and out.
db.cineShow.prd, db.cineShow.prdpower = false, false
ns.BumpSettings()
ns.BuildManagedList()
Pass(3)
Check("the display is faded by a row", ns.IsFaded(display), display:GetAlpha())
Check("the resource row holds the bar", ns.IsHeldPowerBar(bar))
Check("which ignores the display's alpha (ours)", bar:IsIgnoringParentAlpha())
Check("and is out with its row", bar:GetAlpha() <= 0.01, bar:GetAlpha())
Check("the held bar isn't listed", not Listed(bar))
stray:SetIgnoreParentAlpha(true)
local item = Listed(stray)
Check("a part ignoring the display's fade we don't hold is", item and item.why:find("ignores", 1, true) ~= nil,
	item and item.why)
stray:SetIgnoreParentAlpha(false)

-- The resource row on Always, health still hidden: the bar up on purpose.
db.cineShow.prdpower = true
ns.BumpSettings()
ns.BuildManagedList()
Pass(3)
Check("Always: the display still faded", ns.IsFaded(display), display:GetAlpha())
Check("Always: the bar still held", ns.IsHeldPowerBar(bar))
Check("Always: and up with its row", bar:GetAlpha() >= 0.99, bar:GetAlpha())
Check("Always: the held bar isn't listed", not Listed(bar))

print(fails == 0 and "uncoveredprd: all PASS" or ("uncoveredprd: %d FAIL"):format(fails))
os.exit(fails == 0 and 0 or 1)
-- luacheck: pop
